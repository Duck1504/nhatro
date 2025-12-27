import 'package:flutter/material.dart'; // Thư viện UI Flutter
import 'package:cloud_firestore/cloud_firestore.dart'; // Thư viện kết nối Firestore
import 'package:firebase_auth/firebase_auth.dart'; // Thư viện xác thực Firebase
import 'package:flutter/services.dart'; // Thư viện xử lý input
import 'dart:io'; // Thư viện thao tác file
import 'dart:convert'; // Thư viện mã hóa/giải mã JSON
import 'package:http/http.dart' as http; // Thư viện HTTP
import 'package:image_picker/image_picker.dart'; // Thư viện chọn ảnh
import 'package:intl/intl.dart'; // Thư viện định dạng số, tiền tệ

// Thông tin cấu hình Cloudinary để upload ảnh
const String CLOUDINARY_CLOUD_NAME = 'dduckur5o';
const String CLOUDINARY_UPLOAD_PRESET = 'nhatro_upload';

// Kiểu callback khi đăng bài thành công
typedef PostSuccessCallback = void Function();

// Định dạng tiền tệ Việt Nam không có ký hiệu
final currencyFormatter = NumberFormat.currency(
  locale: 'vi_VN',
  symbol: '',
  decimalDigits: 0,
);

// Định dạng input tiền tệ khi nhập liệu
class CurrencyInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final cleanText = newValue.text.replaceAll(RegExp(r'[^0-9]'), ''); // Chỉ lấy số
    if (cleanText.isEmpty) return newValue.copyWith(text: '');
    final formattedText = currencyFormatter.format(double.parse(cleanText)).trim();
    return TextEditingValue(
      text: formattedText,
      selection: TextSelection.collapsed(offset: formattedText.length),
    );
  }
}

// Widget trang đăng bài viết mới
class AddPostPage extends StatefulWidget {
  final PostSuccessCallback onPostSuccess; // Callback khi đăng thành công

  const AddPostPage({super.key, required this.onPostSuccess});

  @override
  State<AddPostPage> createState() => _AddPostPageState();
}

class _AddPostPageState extends State<AddPostPage> {
  // Các controller cho các trường nhập liệu
  final _titleController = TextEditingController(); // Tiêu đề
  final _descriptionController = TextEditingController(); // Mô tả
  final _rentPriceController = TextEditingController(); // Giá thuê
  final _electricityPriceController = TextEditingController(); // Giá điện
  final _waterPriceController = TextEditingController(); // Giá nước
  final _parkingPriceController = TextEditingController(); // Giá giữ xe
  final _garbagePriceController = TextEditingController(); // Giá rác
  final _wifiPriceController = TextEditingController(); // Giá wifi

  List<File> _selectedImages = []; // Danh sách ảnh đã chọn

  final _formKey = GlobalKey<FormState>(); // Key cho form
  bool _isLoading = false; // Trạng thái loading khi đăng bài

  // Trạng thái các loại phí (có tính phí hay miễn phí)
  String _parkingStatus = 'priced';
  String _garbageStatus = 'priced';
  String _wifiStatus = 'priced';
  File? _image360; // Biến lưu ảnh 360 độ

  @override
  void dispose() {
    // Giải phóng bộ nhớ các controller khi widget bị huỷ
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
  // Hàm chọn ảnh 360 độ từ thư viện
  Future<void> _pick360Image() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
    );
    if (picked != null) {
      setState(() {
        _image360 = File(picked.path);
      });
    }
  }

  // Hàm upload ảnh 360 lên Cloudinary, trả về URL ảnh
  Future<String?> _upload360Image(File imageFile) async {
    final url = Uri.parse(
      'https://api.cloudinary.com/v1_1/$CLOUDINARY_CLOUD_NAME/image/upload',
    );
    try {
      final request = http.MultipartRequest('POST', url)
        ..fields['upload_preset'] = CLOUDINARY_UPLOAD_PRESET
        ..files.add(await http.MultipartFile.fromPath('file', imageFile.path));
      final response = await request.send();
      if (response.statusCode == 200) {
        final responseData = await response.stream.toBytes();
        final jsonMap = json.decode(utf8.decode(responseData));
        return jsonMap['secure_url']; // Trả về link ảnh
      }
    } catch (e) {
      print('Upload 360 error: $e');
    }
    return null;
  }

  // Hàm chọn nhiều ảnh thường từ thư viện
  Future<void> _pickImages() async {
    final picker = ImagePicker();
    final pickedFiles = await picker.pickMultiImage(imageQuality: 70);

    if (pickedFiles.isNotEmpty) {
      setState(() {
        _selectedImages = pickedFiles.map((xfile) => File(xfile.path)).toList();
      });
    }
  }

  // Hàm upload nhiều ảnh thường lên Cloudinary, trả về danh sách URL
  Future<List<String>?> _uploadImages(List<File> imageFiles) async {
    if (CLOUDINARY_CLOUD_NAME == 'YOUR_CLOUDINARY_CLOUD_NAME') {
      _showSnackBar('Lỗi: Vui lòng thay YOUR_CLOUDINARY_CLOUD_NAME bằng Cloud Name của bạn.', success: false);
      return null;
    }

    final url = Uri.parse('https://api.cloudinary.com/v1_1/$CLOUDINARY_CLOUD_NAME/image/upload');
    List<String> uploadedUrls = [];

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
            uploadedUrls.add(secureUrl); // Thêm link ảnh vào danh sách
          }
        } else {
          final errorBody = await response.stream.bytesToString();
          print('Lỗi tải ảnh lên Cloudinary: ${response.statusCode}, Body: $errorBody');
          _showSnackBar('Lỗi tải ảnh lên: ${response.statusCode}. Tạm dừng.', success: false);
          return null;
        }
      } catch (e) {
        print('Lỗi HTTP khi tải ảnh: $e');
        _showSnackBar('Lỗi kết nối khi tải ảnh: Vui lòng kiểm tra mạng.', success: false);
        return null;
      }
    }

    return uploadedUrls;
  }

  // Lấy giá trị số từ controller (bỏ ký tự không phải số)
  double _getNumericValue(TextEditingController controller) {
    String text = controller.text.trim();
    String cleanText = text.replaceAll(RegExp(r'[^0-9]'), '');
    return double.tryParse(cleanText) ?? 0.0;
  }

  // Lấy giá trị tiền cho các loại phí, nếu miễn phí thì trả về 0
  double _getPriceValue(String status, TextEditingController controller) {
    if (status == 'free') return 0.0;
    return _getNumericValue(controller);
  }

  // Hàm lưu bài đăng lên Firestore
  Future<void> _savePost() async {
    // Kiểm tra hợp lệ form
    if (!_formKey.currentState!.validate()) {
      return;
    }
    // Kiểm tra đã chọn ảnh chưa
    if (_selectedImages.isEmpty) {
      _showSnackBar('Vui lòng chọn ít nhất một hình ảnh cho bài viết (*).', success: false);
      return;
    }
    setState(() {
      _isLoading = true; // Hiện loading khi bắt đầu đăng
    });

    // Lấy thông tin user hiện tại
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _showSnackBar('Bạn cần đăng nhập để đăng bài viết.');
      setState(() {
        _isLoading = false;
      });
      return;
    }

    // Upload các ảnh thường lên Cloudinary
    final imageUrls = await _uploadImages(_selectedImages);
    if (imageUrls == null) {
      setState(() {
        _isLoading = false;
      });
      return;
    }

    // Upload ảnh 360 nếu có
    String? image360Url;
    if (_image360 != null) {
      image360Url = await _upload360Image(_image360!);
    }

    try {
      // Lấy giá trị các trường nhập liệu
      final rentPrice = _getNumericValue(_rentPriceController);
      final electricityPrice = _getNumericValue(_electricityPriceController);
      final waterPrice = _getNumericValue(_waterPriceController);

      final parkingPrice = _getPriceValue(_parkingStatus, _parkingPriceController);
      final garbagePrice = _getPriceValue(_garbageStatus, _garbagePriceController);
      final wifiPrice = _getPriceValue(_wifiStatus, _wifiPriceController);

      // Lưu dữ liệu bài đăng lên Firestore
      await FirebaseFirestore.instance.collection('posts').add({
        'title': _titleController.text.trim(),
        'description': _descriptionController.text.trim(),
        'imageUrls': imageUrls,
        'image360Url': image360Url,

        'rentPrice': rentPrice,
        'electricityPrice': electricityPrice,
        'waterPrice': waterPrice,

        'parkingStatus': _parkingStatus,
        'parkingPrice': parkingPrice,
        'garbageStatus': _garbageStatus,
        'garbagePrice': garbagePrice,
        'wifiStatus': _wifiStatus,
        'wifiPrice': wifiPrice,

        'isRented': false, // Chưa cho thuê
        'authorId': user.uid, // ID người đăng
        'timestamp': FieldValue.serverTimestamp(), // Thời gian đăng
      });

      _showSnackBar('Đăng tin thành công!', success: true);
      await Future.delayed(const Duration(seconds: 1));
      if (mounted) {
        widget.onPostSuccess(); // Gọi callback khi đăng thành công
      }
    } catch (e) {
      _showSnackBar('Lỗi khi đăng tin: Vui lòng thử lại.');
      print('Firestore error: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // Hiển thị thông báo dạng SnackBar
  void _showSnackBar(String message, {bool success = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: success ? Colors.green : Colors.red,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  // Widget nhập liệu cho các loại phí (giá/miễn phí)
  Widget _buildFeeInput({
    required String label,
    required String status,
    required Function(String?) onStatusChanged,
    required TextEditingController priceController,
  }) {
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
            // Dropdown chọn trạng thái phí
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

            // Nếu có tính phí thì cho nhập giá, nếu miễn phí thì chỉ hiển thị text
            Expanded(
              child: isPriced
                  ? TextFormField(
                controller: priceController,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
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
    // Giao diện chính của trang đăng tin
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
              // --- Thông tin cơ bản ---
              const Text('Thông tin cơ bản', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.indigo)),
              const Divider(color: Colors.indigo, thickness: 1.5),
              const SizedBox(height: 10),

              // Nhập tiêu đề bài đăng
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

              // Chọn nhiều ảnh thường
              _buildImagePicker(),
              const SizedBox(height: 20),

              // Chọn ảnh 360 độ
              _build360ImagePicker(),
              const SizedBox(height: 20),

              // Nhập mô tả chi tiết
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

              // --- Giá thuê & tiện ích ---
              const Text('Giá Thuê & Tiện ích', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.indigo)),
              const Divider(color: Colors.indigo, thickness: 1.5),
              const SizedBox(height: 10),

              // Nhập giá thuê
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

              // Nhập giá điện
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

              // Nhập giá nước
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

              // Nhập phí giữ xe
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

              // Nhập phí rác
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

              // Nhập phí wifi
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

              // Nút đăng tin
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

  // Widget chọn nhiều ảnh thường cho bài đăng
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
            // Hiển thị số lượng ảnh đã chọn
            Text(
              'Đã chọn: ${_selectedImages.length} ảnh',
              style: TextStyle(fontSize: 14, color: _selectedImages.isEmpty ? Colors.red : Colors.green.shade700),
            ),
          ],
        ),
        const SizedBox(height: 8),

        // Nút chọn thêm ảnh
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

        // Hiển thị danh sách ảnh đã chọn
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
                      // Nút xoá ảnh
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
          // Nếu chưa chọn ảnh nào thì hiển thị thông báo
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

  // Widget chọn ảnh 360 độ cho bài đăng
  Widget _build360ImagePicker() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Ảnh 360° (Toàn cảnh phòng)',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        // Khu vực chọn hoặc hiển thị ảnh 360
        GestureDetector(
          onTap: _pick360Image,
          child: Container(
            height: 180,
            width: double.infinity,
            decoration: BoxDecoration(
              border: Border.all(color: Colors.blueGrey),
              borderRadius: BorderRadius.circular(12),
            ),
            child: _image360 == null
                // Nếu chưa chọn thì hiển thị icon và text
                ? const Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.threesixty, size: 50, color: Colors.indigo),
                SizedBox(height: 8),
                Text('Chọn ảnh 360°'),
              ],
            )
                // Nếu đã chọn thì hiển thị ảnh và nút xoá
                : Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.file(
                    _image360!,
                    fit: BoxFit.cover,
                    width: double.infinity,
                    height: 180,
                  ),
                ),
                Positioned(
                  top: 6,
                  right: 6,
                  child: GestureDetector(
                    onTap: () {
                      setState(() {
                        _image360 = null;
                      });
                    },
                    child: const CircleAvatar(
                      radius: 14,
                      backgroundColor: Colors.red,
                      child: Icon(Icons.close, size: 16, color: Colors.white),
                    ),
                  ),
                )
              ],
            ),
          ),
        ),
      ],
    );
  }
}