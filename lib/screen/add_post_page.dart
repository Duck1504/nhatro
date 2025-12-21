import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
// Thư viện mới để xử lý ảnh và giao tiếp HTTP
import 'dart:io';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
// Thư viện mới cho định dạng tiền tệ
import 'package:intl/intl.dart';

// ĐIỀN THÔNG TIN CLOUDINARY CỦA BẠN VÀO ĐÂY
// ------------------------------------------------
const String CLOUDINARY_CLOUD_NAME = 'dduckur5o';
const String CLOUDINARY_UPLOAD_PRESET = 'nhatro_upload';
// ------------------------------------------------

// Định nghĩa kiểu cho callback (Nếu chưa có trong AddPostPage)
typedef PostSuccessCallback = void Function();

// Định dạng tiền tệ VND (sử dụng dấu phẩy làm dấu phân cách hàng nghìn)
final currencyFormatter = NumberFormat.currency(
  locale: 'vi_VN',
  symbol: '', // Không hiển thị ký hiệu tiền tệ (VND)
  decimalDigits: 0, // Không hiển thị số thập phân
);

// Formatter tùy chỉnh để tự động thêm dấu phân cách hàng nghìn
class CurrencyInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue,
      TextEditingValue newValue,
      ) {
    if (newValue.text.isEmpty) {
      return newValue.copyWith(text: '');
    }

    // Lấy giá trị số nguyên từ chuỗi (loại bỏ tất cả ký tự không phải số)
    String cleanText = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleanText.isEmpty) {
      return newValue.copyWith(text: '');
    }

    // Chuyển đổi thành số và định dạng lại
    final double value = double.parse(cleanText);
    String formattedText = currencyFormatter.format(value).trim();

    // Điều chỉnh vị trí con trỏ
    return TextEditingValue(
      text: formattedText,
      selection: TextSelection.collapsed(offset: formattedText.length),
    );
  }
}

// Trang cho phép người dùng thêm bài viết mới (Đăng tin cho thuê)
class AddPostPage extends StatefulWidget {
  // 1. THÊM THAM SỐ BẮT BUỘC ĐỂ TRUYỀN HÀM CALLBACK TỪ HOMEPAGE
  final PostSuccessCallback onPostSuccess;

  const AddPostPage({super.key, required this.onPostSuccess});

  @override
  State<AddPostPage> createState() => _AddPostPageState();
}

class _AddPostPageState extends State<AddPostPage> {
  // Bộ điều khiển cho các trường nhập liệu
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _rentPriceController = TextEditingController();
  final _electricityPriceController = TextEditingController();
  final _waterPriceController = TextEditingController();
  final _parkingPriceController = TextEditingController();
  final _garbagePriceController = TextEditingController();
  final _wifiPriceController = TextEditingController();

  // Biến đã cập nhật: Thay thế File? bằng List<File>
  List<File> _selectedImages = [];

  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false; // Trạng thái tải khi đang đăng bài

  // Trạng thái cho các dịch vụ có thể Miễn phí ('priced' hoặc 'free')
  String _parkingStatus = 'priced';
  String _garbageStatus = 'priced';
  String _wifiStatus = 'priced';

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _rentPriceController.dispose();
    _electricityPriceController.dispose();
    _waterPriceController.dispose();
    _parkingPriceController.dispose();
    _garbagePriceController.dispose();
    _wifiPriceController.dispose();
    super.dispose();
  }

  // Hàm chọn NHIỀU ảnh từ thư viện
  Future<void> _pickImages() async {
    final picker = ImagePicker();
    // Sử dụng pickMultiImage để chọn nhiều tệp
    final pickedFiles = await picker.pickMultiImage(imageQuality: 70);

    if (pickedFiles.isNotEmpty) {
      setState(() {
        // Chuyển danh sách XFile sang danh sách File
        _selectedImages = pickedFiles.map((xfile) => File(xfile.path)).toList();
      });
    }
  }

  // Hàm tải một danh sách ảnh lên Cloudinary và trả về List<String> URL
  Future<List<String>?> _uploadImages(List<File> imageFiles) async {
    if (CLOUDINARY_CLOUD_NAME == 'YOUR_CLOUDINARY_CLOUD_NAME') {
      _showSnackBar('Lỗi: Vui lòng thay YOUR_CLOUDINARY_CLOUD_NAME bằng Cloud Name của bạn.', success: false);
      return null;
    }

    final url = Uri.parse('https://api.cloudinary.com/v1_1/$CLOUDINARY_CLOUD_NAME/image/upload');
    List<String> uploadedUrls = [];

    // Lặp qua từng tệp ảnh để tải lên
    for (final imageFile in imageFiles) {
      try {
        final request = http.MultipartRequest('POST', url)
          ..fields['upload_preset'] = CLOUDINARY_UPLOAD_PRESET
          ..files.add(await http.MultipartFile.fromPath('file', imageFile.path));

        final response = await request.send();

        if (response.statusCode == 200) {
          final responseData = await response.stream.toBytes();
          final responseString = utf8.decode(responseData);
          final jsonMap = json.decode(responseString);

          final secureUrl = jsonMap['secure_url'] as String?;
          if (secureUrl != null) {
            uploadedUrls.add(secureUrl);
          }
        } else {
          final errorBody = await response.stream.bytesToString();
          print('Lỗi tải ảnh lên Cloudinary: ${response.statusCode}, Body: $errorBody');
          _showSnackBar('Lỗi tải ảnh lên: ${response.statusCode}. Tạm dừng.', success: false);
          return null; // Dừng toàn bộ quá trình tải nếu có lỗi
        }
      } catch (e) {
        print('Lỗi HTTP khi tải ảnh: $e');
        _showSnackBar('Lỗi kết nối khi tải ảnh: Vui lòng kiểm tra mạng.', success: false);
        return null;
      }
    }

    return uploadedUrls;
  }

  // HÀM CẬP NHẬT: Lấy giá trị số từ TextEditingController đã được định dạng
  // Loại bỏ dấu phân cách hàng nghìn (dấu phẩy) trước khi parse sang double
  double _getNumericValue(TextEditingController controller) {
    String text = controller.text.trim();
    // Loại bỏ tất cả dấu phẩy (dấu phân cách hàng nghìn) và dấu chấm (dấu phân cách thập phân)
    // Giữ lại ký tự số
    String cleanText = text.replaceAll(RegExp(r'[^0-9]'), '');
    return double.tryParse(cleanText) ?? 0.0;
  }

  // Hàm hỗ trợ lấy giá trị tiền (0 nếu miễn phí, hoặc giá trị nhập vào)
  double _getPriceValue(String status, TextEditingController controller) {
    if (status == 'free') return 0.0;
    return _getNumericValue(controller); // Sử dụng hàm mới để lấy giá trị số
  }

  // Hàm để lưu bài viết vào Firestore
  Future<void> _savePost() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    // Bắt buộc phải chọn ảnh (tối thiểu 1 ảnh)
    if (_selectedImages.isEmpty) {
      _showSnackBar('Vui lòng chọn ít nhất một hình ảnh cho bài viết (*).', success: false);
      return;
    }

    setState(() {
      _isLoading = true; // Bắt đầu tải
    });

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _showSnackBar('Bạn cần đăng nhập để đăng bài viết.');
      setState(() {
        _isLoading = false;
      });
      return;
    }

    // BẮT ĐẦU TẢI NHIỀU ẢNH LÊN CLOUDINARY
    final imageUrls = await _uploadImages(_selectedImages);

    if (imageUrls == null) {
      // Dừng nếu tải ảnh thất bại (Hàm _uploadImages đã hiển thị Snackbar lỗi)
      setState(() {
        _isLoading = false;
      });
      return;
    }

    try {
      // Lấy các giá trị cuối cùng cho dịch vụ (Sử dụng hàm _getNumericValue cho các trường giá cố định)
      final rentPrice = _getNumericValue(_rentPriceController);
      final electricityPrice = _getNumericValue(_electricityPriceController);
      final waterPrice = _getNumericValue(_waterPriceController);

      // Dịch vụ có thể miễn phí (Sử dụng hàm _getPriceValue)
      final parkingPrice = _getPriceValue(_parkingStatus, _parkingPriceController);
      final garbagePrice = _getPriceValue(_garbageStatus, _garbagePriceController);
      final wifiPrice = _getPriceValue(_wifiStatus, _wifiPriceController);

      // Thực hiện thêm bài viết vào bộ sưu tập 'posts'
      await FirebaseFirestore.instance.collection('posts').add({
        'title': _titleController.text.trim(),
        'description': _descriptionController.text.trim(),
        'imageUrls': imageUrls, // SỬ DỤNG DANH SÁCH URL MỚI

        // Chi tiết giá cả
        'rentPrice': rentPrice,
        'electricityPrice': electricityPrice,
        'waterPrice': waterPrice,

        // Dịch vụ có thể miễn phí
        'parkingStatus': _parkingStatus,
        'parkingPrice': parkingPrice,
        'garbageStatus': _garbageStatus,
        'garbagePrice': garbagePrice,
        'wifiStatus': _wifiStatus,
        'wifiPrice': wifiPrice,
        'isRented': false,
        'authorId': user.uid, // ID người dùng hiện tại
        'timestamp': FieldValue.serverTimestamp(), // Dấu thời gian
      });

      _showSnackBar('Đăng tin thành công!', success: true);
      await Future.delayed(const Duration(seconds: 1));

      if (mounted) {
        // 2. FIX LỖI: Gọi callback để thông báo cho HomePage chuyển tab,
        // thay vì sử dụng Navigator.pop() có thể gây màn hình đen.
        widget.onPostSuccess();
      }
    } catch (e) {
      _showSnackBar('Lỗi khi đăng tin: Vui lòng thử lại.');
      print('Firestore error: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false; // Kết thúc tải
        });
      }
    }
  }

  // Hàm hiển thị Snackbar
  void _showSnackBar(String message, {bool success = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: success ? Colors.green : Colors.red,
        duration: const Duration(seconds: 3), // Tăng thời gian hiển thị lỗi
      ),
    );
  }

  // Widget riêng để tạo trường nhập liệu cho các dịch vụ (Giữ xe, Rác, Wifi)
  Widget _buildFeeInput({
    required String label,
    required String status,
    required Function(String?) onStatusChanged,
    required TextEditingController priceController,
  }) {
    // Sử dụng Formatter mới cho trường nhập giá tiền
    final isPriced = status == 'priced';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.black87),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            // Dropdown để chọn trạng thái (Giá hoặc Miễn phí)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade400),
                borderRadius: BorderRadius.circular(12),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: status,
                  items: const [
                    DropdownMenuItem(
                      value: 'priced',
                      child: Text('Giá', style: TextStyle(color: Colors.indigo)),
                    ),
                    DropdownMenuItem(
                      value: 'free',
                      child: Text('Miễn phí', style: TextStyle(color: Colors.green)),
                    ),
                  ],
                  onChanged: onStatusChanged,
                ),
              ),
            ),
            const SizedBox(width: 10),

            // Trường nhập giá tiền (chỉ hiển thị nếu trạng thái là 'priced')
            Expanded(
              child: isPriced
                  ? TextFormField(
                controller: priceController,
                keyboardType: TextInputType.number,
                // CẬP NHẬT: SỬ DỤNG CURRENCY INPUT FORMATTER
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly, // Chỉ cho phép nhập số
                  CurrencyInputFormatter(),
                ],
                decoration: InputDecoration(
                  hintText: 'Nhập giá (VND)',
                  suffixText: 'VND',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
                ),
                validator: (value) {
                  if (isPriced) {
                    // Loại bỏ dấu phân cách để kiểm tra giá trị số
                    String cleanValue = value?.replaceAll(RegExp(r'[^0-9]'), '') ?? '';
                    if (cleanValue.isEmpty) {
                      return 'Vui lòng nhập giá tiền';
                    }
                    if (double.tryParse(cleanValue) == null || double.tryParse(cleanValue)! <= 0) {
                      return 'Giá tiền không hợp lệ';
                    }
                  }
                  return null;
                },
              )
                  : const Text(
                'Không tính phí',
                style: TextStyle(fontStyle: FontStyle.italic, color: Colors.green),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Đăng Tin Cho Thuê Mới'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // PHẦN THÔNG TIN CƠ BẢN
              const Text('Thông tin cơ bản', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.indigo)),
              const Divider(color: Colors.indigo, thickness: 1.5),
              const SizedBox(height: 10),

              // 1. Tiêu đề
              TextFormField(
                controller: _titleController,
                decoration: InputDecoration(
                  labelText: 'Tiêu đề tin đăng (*)',
                  hintText: 'Ví dụ: Cho thuê phòng trọ giá rẻ Q.1',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  prefixIcon: const Icon(Icons.title),
                ),
                validator: (value) => value == null || value.isEmpty ? 'Vui lòng nhập tiêu đề' : null,
              ),
              const SizedBox(height: 20),

              // 2. Chọn Ảnh
              _buildImagePicker(),
              const SizedBox(height: 20),

              // 3. Mô tả
              TextFormField(
                controller: _descriptionController,
                decoration: InputDecoration(
                  labelText: 'Mô tả chi tiết (*)',
                  hintText: 'Nhập mô tả về phòng, tiện ích, khu vực...',
                  alignLabelWithHint: true,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  prefixIcon: const Icon(Icons.article),
                ),
                maxLines: 6,
                minLines: 3,
                validator: (value) => value == null || value.isEmpty ? 'Vui lòng nhập mô tả' : null,
              ),
              const SizedBox(height: 30),

              // PHẦN GIÁ CẢ & DỊCH VỤ
              const Text('Giá Thuê & Tiện ích', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.indigo)),
              const Divider(color: Colors.indigo, thickness: 1.5),
              const SizedBox(height: 10),

              // 4. Tiền nhà (Giá thuê) - CẬP NHẬT FORMATTER
              TextFormField(
                controller: _rentPriceController,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  CurrencyInputFormatter(),
                ],
                decoration: InputDecoration(
                  labelText: 'Giá thuê nhà/phòng (VND) (*)',
                  hintText: 'Ví dụ: 3,000,000',
                  suffixText: 'VND/tháng',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  prefixIcon: const Icon(Icons.home),
                ),
                validator: (value) {
                  String cleanValue = value?.replaceAll(RegExp(r'[^0-9]'), '') ?? '';
                  if (cleanValue.isEmpty) return 'Vui lòng nhập giá thuê';
                  if (double.tryParse(cleanValue) == null || double.tryParse(cleanValue)! <= 0) return 'Giá tiền không hợp lệ';
                  return null;
                },
              ),
              const SizedBox(height: 20),

              // 5. Tiền điện - CẬP NHẬT FORMATTER
              TextFormField(
                controller: _electricityPriceController,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  CurrencyInputFormatter(),
                ],
                decoration: InputDecoration(
                  labelText: 'Tiền điện (VND)',
                  hintText: 'Ví dụ: 3,000',
                  suffixText: 'VND/kWh',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  prefixIcon: const Icon(Icons.power),
                ),
                validator: (value) {
                  String cleanValue = value?.replaceAll(RegExp(r'[^0-9]'), '') ?? '';
                  if (cleanValue.isNotEmpty && (double.tryParse(cleanValue) == null || double.tryParse(cleanValue)! <= 0)) {
                    return 'Giá tiền không hợp lệ';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),

              // 6. Tiền nước - CẬP NHẬT FORMATTER
              TextFormField(
                controller: _waterPriceController,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  CurrencyInputFormatter(),
                ],
                decoration: InputDecoration(
                  labelText: 'Tiền nước (VND)',
                  hintText: 'Ví dụ: 80,000',
                  suffixText: 'VND/người hoặc m³',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  prefixIcon: const Icon(Icons.water_drop),
                ),
                validator: (value) {
                  String cleanValue = value?.replaceAll(RegExp(r'[^0-9]'), '') ?? '';
                  if (cleanValue.isNotEmpty && (double.tryParse(cleanValue) == null || double.tryParse(cleanValue)! <= 0)) {
                    return 'Giá tiền không hợp lệ';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 30),

              // 7. Tiền Giữ xe (Đã được cập nhật bên trong _buildFeeInput)
              _buildFeeInput(
                label: '7. Tiền Giữ xe',
                status: _parkingStatus,
                onStatusChanged: (newValue) {
                  setState(() {
                    _parkingStatus = newValue!;
                  });
                },
                priceController: _parkingPriceController,
              ),

              // 8. Tiền Rác (Đã được cập nhật bên trong _buildFeeInput)
              _buildFeeInput(
                label: '8. Tiền Rác',
                status: _garbageStatus,
                onStatusChanged: (newValue) {
                  setState(() {
                    _garbageStatus = newValue!;
                  });
                },
                priceController: _garbagePriceController,
              ),

              // 9. Tiền WiFi (Đã được cập nhật bên trong _buildFeeInput)
              _buildFeeInput(
                label: '9. Tiền WiFi',
                status: _wifiStatus,
                onStatusChanged: (newValue) {
                  setState(() {
                    _wifiStatus = newValue!;
                  });
                },
                priceController: _wifiPriceController,
              ),

              const SizedBox(height: 20),

              // Nút Đăng Bài
              ElevatedButton(
                onPressed: _isLoading ? null : _savePost,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.indigo,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 5,
                ),
                child: _isLoading
                    ? const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    ),
                    SizedBox(width: 10),
                    Text('Đang đăng...', style: TextStyle(fontSize: 18)),
                  ],
                )
                    : const Text(
                  'Đăng Tin Ngay',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  // Widget đã cập nhật: Chọn và hiển thị NHIỀU ảnh
  Widget _buildImagePicker() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Hình ảnh (*)',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.black87),
            ),
            Text(
              'Đã chọn: ${_selectedImages.length} ảnh',
              style: TextStyle(fontSize: 14, color: _selectedImages.isEmpty ? Colors.red : Colors.green.shade700),
            ),
          ],
        ),
        const SizedBox(height: 8),

        // Nút chọn ảnh mới (sử dụng _pickImages)
        ElevatedButton.icon(
          onPressed: _pickImages,
          icon: const Icon(Icons.photo_library),
          label: const Text('Chọn Thêm Ảnh'),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.teal,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Hiển thị danh sách ảnh đã chọn dưới dạng cuộn ngang
        if (_selectedImages.isNotEmpty)
          SizedBox(
            height: 120,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: _selectedImages.length,
              itemBuilder: (context, index) {
                final imageFile = _selectedImages[index];
                return Padding(
                  padding: EdgeInsets.only(right: 8.0),
                  child: Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.file(
                          imageFile,
                          fit: BoxFit.cover,
                          width: 100,
                          height: 120,
                        ),
                      ),
                      // Nút xóa ảnh
                      Positioned(
                        top: 0,
                        right: 0,
                        child: GestureDetector(
                          onTap: () {
                            setState(() {
                              _selectedImages.removeAt(index);
                            });
                          },
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.red.shade600,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.close,
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          )
        else
          Container(
            height: 120,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade300, style: BorderStyle.solid),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              'Vui lòng chọn ít nhất một ảnh để đăng tin',
              style: TextStyle(color: Colors.grey.shade600),
            ),
          ),
      ],
    );
  }
}