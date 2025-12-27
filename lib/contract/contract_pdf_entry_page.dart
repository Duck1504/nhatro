import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../model/post_model.dart';
import 'contract_preview_page.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class ContractDataEntryPage extends StatefulWidget {
  final PostModel post;

  const ContractDataEntryPage({super.key, required this.post});

  @override
  State<ContractDataEntryPage> createState() => _ContractDataEntryPageState();
}

class _ContractDataEntryPageState extends State<ContractDataEntryPage> {
  final _formKey = GlobalKey<FormState>();

  // Controllers cho thông tin người thuê
  final _tenantNameController = TextEditingController();
  final _tenantDobController = TextEditingController();
  final _tenantHkController = TextEditingController();
  final _tenantCmndController = TextEditingController();
  final _tenantIssueDateController = TextEditingController();
  final _tenantIssuePlaceController = TextEditingController();
  final _tenantPhoneController = TextEditingController();

  // Controllers cho thông tin Hợp đồng
  final _contractDurationController = TextEditingController(text: '12'); // Mặc định 12 tháng
  final _depositController = TextEditingController(); // Tiền đặt cọc (Sẽ set mặc định)
  final _numVehiclesController = TextEditingController(text: '0'); // Số lượng xe

  final Color primaryColor = const Color(0xFF1E88E5);
  final DateFormat _dateFormat = DateFormat('dd/MM/yyyy');

  @override
  void initState() {
    super.initState();
    // Tiền cọc mặc định bằng giá thuê (1 tháng)
    _depositController.text = widget.post.rentPrice.round().toString();
    _autoFillFromStudentCard();
    // Thêm listener để tính toán lại phí giữ xe khi số lượng xe thay đổi
    _numVehiclesController.addListener(() {
      setState(() {
        // Cần re-render để cập nhật totalFixedServiceFee
      });
    });
  }

  @override
  void dispose() {
    _tenantNameController.dispose();
    _tenantDobController.dispose();
    _tenantHkController.dispose();
    _tenantCmndController.dispose();
    _tenantIssueDateController.dispose();
    _tenantIssuePlaceController.dispose();
    _tenantPhoneController.dispose();
    _contractDurationController.dispose();
    _depositController.dispose();
    _numVehiclesController.removeListener(() => setState(() {}));
    _numVehiclesController.dispose();
    super.dispose();
  }
  Future<void> _autoFillFromStudentCard() async {
  final user = FirebaseAuth.instance.currentUser;
  if (user == null) return;

  final doc = await FirebaseFirestore.instance
      .collection('artifacts')
      .doc('default-app-id') // ⚠️ đúng appId bạn dùng lúc lưu
      .collection('users')
      .doc(user.uid)
      .collection('user_profile')
      .doc('details')
      .get();

  if (!doc.exists) {
    debugPrint('❌ Không tìm thấy dữ liệu sinh viên');
    return;
  }

  final data = doc.data()!;
  debugPrint('✅ DATA OCR: $data');

  setState(() {
    _tenantNameController.text = data['displayName'] ?? '';
    _tenantDobController.text = data['dateOfBirth'] ?? '';
  });
}


  Future<void> _selectDate(BuildContext context, TextEditingController controller) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(1900),
      lastDate: DateTime(2101),
    );
    if (picked != null) {
      setState(() {
        controller.text = _dateFormat.format(picked);
      });
    }
  }

  void _navigateToPreview() {
    if (_formKey.currentState!.validate()) {
      final tenantData = {
        'name': _tenantNameController.text.trim(),
        'dob': _tenantDobController.text.trim(),
        'hk': _tenantHkController.text.trim(),
        'cmnd': _tenantCmndController.text.trim(),
        'issueDate': _tenantIssueDateController.text.trim(),
        'issuePlace': _tenantIssuePlaceController.text.trim(),
        'phone': _tenantPhoneController.text.trim(),
        'duration': _contractDurationController.text.trim(),
        'deposit': double.tryParse(_depositController.text) ?? widget.post.rentPrice,
        'numVehicles': int.tryParse(_numVehiclesController.text) ?? 0, // Lưu số lượng xe
      };

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ContractPreviewPage(
            post: widget.post,
            tenantData: tenantData,
          ),
        ),
      );
    }
  }

  Widget _buildTextField(
      TextEditingController controller,
      String label, {
        String? hint,
        TextInputType keyboardType = TextInputType.text,
        List<TextInputFormatter>? inputFormatters,
        bool isDate = false,
      }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: TextFormField(
        controller: controller,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
          suffixIcon: isDate ? IconButton(
            icon: Icon(Icons.calendar_today, color: primaryColor),
            onPressed: () => _selectDate(context, controller),
          ) : null,
        ),
        keyboardType: keyboardType,
        inputFormatters: inputFormatters,
        readOnly: isDate,
        validator: (value) {
          if (value == null || value.isEmpty) {
            return 'Vui lòng nhập $label';
          }
          return null;
        },
      ),
    );
  }

  Widget _buildNumberField(
      TextEditingController controller,
      String label, {
        String? hint,
        String suffixText = 'VNĐ',
        bool isInteger = false,
      }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: TextFormField(
        controller: controller,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
          suffixText: suffixText,
        ),
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        onChanged: (value) {
          // Chỉ cần gọi setState cho trường số lượng xe để cập nhật phí
          if (controller == _numVehiclesController) {
            setState(() {});
          }
        },
        validator: (value) {
          if (value == null || value.isEmpty) {
            return 'Vui lòng nhập $label';
          }
          if (isInteger && int.tryParse(value) == null) {
            return 'Giá trị phải là số nguyên';
          }
          if (!isInteger && double.tryParse(value) == null) {
            return 'Giá trị phải là số';
          }
          return null;
        },
      ),
    );
  }

  // Hàm định dạng tiền tệ
  String _formatCurrency(double amount) {
    final formatter = NumberFormat('#,##0', 'vi_VN');
    return formatter.format(amount);
  }

  // Hàm xử lý trạng thái chi phí để hiển thị trên UI
  String _getCostDisplay(String status, double price, String unit) {
    if (status.toLowerCase() == 'free') {
      return 'Miễn phí';
    }
    if (status.toLowerCase() == 'included') {
      return 'Đã bao gồm trong tiền thuê';
    }
    return '${_formatCurrency(price)} $unit';
  }

  // *** HÀM ĐÃ SỬA: KHẮC PHỤC LỖI OVERFLOW (Row/Flexible) ***
  // Thêm tùy chọn isTotal để dòng Tổng Cộng nổi bật hơn
  Widget _buildInfoRow(String label, String value, IconData icon, {bool isTotal = false}) {
    final Color textColor = isTotal ? Colors.red.shade700 : primaryColor;
    final FontWeight fontWeight = isTotal ? FontWeight.bold : FontWeight.w600;
    final double fontSize = isTotal ? 17 : 16;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: isTotal ? 22 : 20, color: textColor),
          const SizedBox(width: 8),

          // Label: Đảm bảo nhãn không bị tràn
          Text(
            label,
            style: TextStyle(fontSize: fontSize, fontWeight: fontWeight, color: Colors.black87),
          ),

          // Spacer: Đẩy phần tử tiếp theo ra mép phải
          const Spacer(),

          // Value: Đặt trong Flexible để GIỚI HẠN CHIỀU RỘNG, KHẮC PHỤC LỖI OVERFLOW
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right, // Căn phải cho số tiền
              overflow: TextOverflow.ellipsis, // Đảm bảo không bị tràn (hiện ...)
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: fontWeight,
                color: textColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
  // --------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    // Tính toán chi phí dịch vụ để hiển thị
    final double garbageCost = widget.post.garbageStatus.toLowerCase() == 'priced' ? widget.post.garbagePrice : 0.0;
    final String garbageDisplay = _getCostDisplay(widget.post.garbageStatus, widget.post.garbagePrice, 'VNĐ/tháng');

    final double wifiCost = widget.post.wifiStatus.toLowerCase() == 'priced' ? widget.post.wifiPrice : 0.0;
    final String wifiDisplay = _getCostDisplay(widget.post.wifiStatus, widget.post.wifiPrice, 'VNĐ/tháng');

    // Tính phí giữ xe: Dựa trên số lượng xe nhập
    final int numVehicles = int.tryParse(_numVehiclesController.text) ?? 0;
    final double parkingPricePerVehicle = widget.post.parkingPrice;
    final double parkingCost = widget.post.parkingStatus.toLowerCase() == 'priced' ? (parkingPricePerVehicle * numVehicles) : 0.0;
    final String parkingDisplay = widget.post.parkingStatus.toLowerCase() == 'priced'
        ? '${_formatCurrency(parkingPricePerVehicle)} VNĐ/xe/tháng'
        : _getCostDisplay(widget.post.parkingStatus, widget.post.parkingPrice, '');

    final double totalFixedServiceFee = garbageCost + wifiCost + parkingCost;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Điền Thông Tin Hợp Đồng'),
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              // --- THÔNG TIN NGƯỜI THUÊ ---
              const Text(
                'Thông Tin Người Thuê (Bên B)',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.black87),
              ),
              const Divider(height: 25, thickness: 2),

              _buildTextField(_tenantNameController, 'Họ và Tên'),
              _buildTextField(_tenantDobController, 'Ngày Sinh', isDate: true),
              _buildTextField(_tenantHkController, 'Nơi Đăng Ký Hộ Khẩu'),

              _buildTextField(
                _tenantCmndController,
                'Số CMND/CCCD',
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              ),
              _buildTextField(_tenantIssueDateController, 'Ngày Cấp CMND/CCCD', isDate: true),
              _buildTextField(_tenantIssuePlaceController, 'Nơi Cấp CMND/CCCD'),
              _buildTextField(
                _tenantPhoneController,
                'Số Điện Thoại',
                keyboardType: TextInputType.phone,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              ),

              const SizedBox(height: 30),
              // --- CHI TIẾT HỢP ĐỒNG ---
              const Text(
                'Chi Tiết Hợp Đồng & Chi Phí',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.black87),
              ),
              const Divider(height: 25, thickness: 2),

              // Thời hạn thuê
              _buildNumberField(
                _contractDurationController,
                'Thời hạn thuê',
                suffixText: 'tháng',
                hint: 'Ví dụ: 12',
                isInteger: true,
              ),

              // Tiền đặt cọc (Mặc định 1 tháng thuê)
              _buildNumberField(
                _depositController,
                'Tiền đặt cọc (Mặc định ${_formatCurrency(widget.post.rentPrice)} VNĐ)',
                hint: 'Chỉ thay đổi nếu có thỏa thuận khác',
              ),

              // Số lượng xe (Mới)
              _buildNumberField(
                _numVehiclesController,
                'Số lượng xe (cần tính phí giữ xe)',
                suffixText: 'xe',
                hint: 'Ví dụ: 1',
                isInteger: true,
              ),

              const SizedBox(height: 20),
              const Text(
                'Tóm tắt Chi phí Dịch vụ hàng tháng:',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: Colors.blueGrey),
              ),
              const SizedBox(height: 10),

              // Chi phí cố định từ bài đăng
              _buildInfoRow('Giá thuê:', '${_formatCurrency(widget.post.rentPrice)} VNĐ/tháng', Icons.home),
              _buildInfoRow('Giá điện:', '${_formatCurrency(widget.post.electricityPrice)} VNĐ/kWh', Icons.electric_bolt),
              _buildInfoRow('Giá nước:', '${_formatCurrency(widget.post.waterPrice)} VNĐ/khối', Icons.water_drop),

              // Chi phí dịch vụ
              _buildInfoRow('Phí Rác:', garbageDisplay, Icons.delete),
              _buildInfoRow('Phí WiFi:', wifiDisplay, Icons.wifi),
              _buildInfoRow('Phí Giữ Xe (${numVehicles} xe):', parkingCost > 0 ? '${_formatCurrency(parkingCost)} VNĐ/tháng' : parkingDisplay, Icons.two_wheeler),

              const Divider(height: 20, thickness: 2, color: Colors.black54),
              // *** DÒNG ĐÃ SỬA LẠI CÁCH GỌI HÀM VÀ THÊM isTotal = true ***
              _buildInfoRow(
                  'TỔNG PHÍ CỐ ĐỊNH:',
                  '${_formatCurrency(totalFixedServiceFee + widget.post.rentPrice)} VNĐ/tháng',
                  Icons.calculate,
                  isTotal: true // Dòng này sẽ in đậm và nổi bật hơn
              ),
              // ------------------------------------------------------------


              const SizedBox(height: 40),

              ElevatedButton.icon(
                onPressed: _navigateToPreview,
                icon: const Icon(Icons.arrow_forward),
                label: const Text(
                  'Tiếp tục đến Ký tên & Xem trước Hợp đồng',
                  style: TextStyle(fontSize: 16),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryColor,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 55),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}