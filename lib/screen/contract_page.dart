import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../model/post_model.dart';

class ContractPage extends StatelessWidget {
  final PostModel post;
  final String dummyPhoneNumber = '0901234567'; // Giả định số điện thoại chủ nhà

  const ContractPage({super.key, required this.post});

  // Hàm định dạng tiền tệ
  String _formatCurrency(double amount) {
    final formatter = NumberFormat('#,##0', 'vi_VN');
    return '${formatter.format(amount)} VND';
  }

  // Tiêu đề phần trong hợp đồng
  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 20.0, bottom: 8.0),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: Color(0xFF1E88E5), // Màu xanh dương nổi bật
        ),
      ),
    );
  }

  // Nội dung chi tiết hợp đồng
  Widget _buildContractDetail(String label, String value, {bool isHeader = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              '$label:',
              style: TextStyle(
                fontSize: 15,
                fontWeight: isHeader ? FontWeight.bold : FontWeight.w500,
                color: Colors.grey.shade700,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 15,
                fontWeight: isHeader ? FontWeight.bold : FontWeight.normal,
                color: isHeader ? Colors.red.shade700 : Colors.black,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Giả định các giá trị mặc định cho hợp đồng
    const String landlordName = 'Nguyễn Văn A';
    const String tenantName = 'Khách Thuê (Bạn)';
    const String address = 'Địa chỉ căn hộ/phòng trọ'; // Sẽ dùng địa chỉ từ post.location sau này

    return Scaffold(
      appBar: AppBar(
        title: const Text('Hợp Đồng Thuê Phòng Mẫu'),
        backgroundColor: const Color(0xFF1E88E5),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(15),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 10,
                spreadRadius: 2,
              ),
            ],
          ),
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Center(
                child: Text(
                  'HỢP ĐỒNG THUÊ TÀI SẢN (MẪU)',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.black87),
                ),
              ),
              // ĐÃ SỬA LỖI: BỎ 'const' KHỎI CENTER VÌ NÓ CHỨA BIẾN 'post.authorId'
              Center(
                child: Text(
                  'Số: 2024/${post.authorId}',
                  style: const TextStyle(fontStyle: FontStyle.italic),
                ),
              ),
              const Divider(height: 30, color: Colors.grey),

              // 1. THÔNG TIN CÁC BÊN
              _buildSectionTitle('1. Thông Tin Các Bên'),
              _buildContractDetail('Bên Cho Thuê (Bên A)', landlordName),
              _buildContractDetail('Số điện thoại (Bên A)', dummyPhoneNumber),
              _buildContractDetail('Bên Thuê (Bên B)', tenantName),
              _buildContractDetail('Địa điểm Thuê', address),

              // 2. TÀI SẢN CHO THUÊ
              _buildSectionTitle('2. Tài Sản Cho Thuê'),
              _buildContractDetail('Loại hình', 'Phòng trọ/Căn hộ'),
              _buildContractDetail('Tên bài đăng', post.title),


              // 4. CHI PHÍ DỊCH VỤ
              _buildSectionTitle('4. Chi Phí Dịch Vụ Khác'),
              _buildContractDetail('Tiền Điện', _formatCurrency(post.electricityPrice) + '/kWh'),
              _buildContractDetail('Tiền Nước', _formatCurrency(post.waterPrice) + '/người/m³'),
              _buildContractDetail('Tiền Giữ Xe', post.parkingStatus == 'free' ? 'Miễn phí' : _formatCurrency(post.parkingPrice)),
              _buildContractDetail('Tiền WiFi', post.wifiStatus == 'free' ? 'Miễn phí' : _formatCurrency(post.wifiPrice)),
              _buildContractDetail('Tiền Rác', post.garbageStatus == 'free' ? 'Miễn phí' : _formatCurrency(post.garbagePrice)),

              // 5. ĐIỀU KHOẢN CHUNG (Tóm tắt)
              _buildSectionTitle('5. Điều Khoản Chung (Tóm Tắt)'),
              const Text(
                '- Hai bên cam kết thực hiện đúng các điều khoản đã thỏa thuận.',
                style: TextStyle(fontSize: 15),
              ),
              const Text(
                '- Bất kỳ tranh chấp nào sẽ được giải quyết bằng thương lượng trên tinh thần hợp tác.',
                style: TextStyle(fontSize: 15),
              ),
              const SizedBox(height: 30),

              // Chữ ký
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  Column(
                    children: [
                      const Text('BÊN CHO THUÊ', style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 50),
                      Text(landlordName, style: const TextStyle(fontStyle: FontStyle.italic)),
                    ],
                  ),
                  Column(
                    children: [
                      const Text('BÊN THUÊ', style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 50),
                      Text(tenantName, style: const TextStyle(fontStyle: FontStyle.italic)),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 40),
              Center(
                child: Text(
                  'Lưu ý: Đây là bản hợp đồng mẫu. Vui lòng liên hệ trực tiếp với chủ nhà để ký kết chính thức.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: Colors.orange.shade800, fontStyle: FontStyle.italic),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}