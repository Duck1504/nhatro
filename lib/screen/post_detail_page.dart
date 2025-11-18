import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';
import '../model/post_model.dart';
import 'package:intl/intl.dart'; // Để định dạng tiền tệ
import 'contract_page.dart';
// Trang chi tiết hiển thị toàn bộ nội dung bài đăng
class PostDetailPage extends StatefulWidget {
  final PostModel post;

  const PostDetailPage({super.key, required this.post});

  @override
  State<PostDetailPage> createState() => _PostDetailPageState();
}

class _PostDetailPageState extends State<PostDetailPage> {
  // Biến để theo dõi ảnh hiện tại trong PageView
  int _currentPage = 0;

  // Hàm định dạng tiền tệ Việt Nam (VND)
  String _formatCurrency(double amount) {
    final formatter = NumberFormat('#,##0', 'vi_VN');
    return '${formatter.format(amount)} VND';
  }

  // Hàm gọi điện thoại (Sử dụng URL Launcher) - Được dùng cho nút 'Thuê Phòng'
  void _callOwner(String phoneNumber) async {
    final Uri phoneUri = Uri(scheme: 'tel', path: phoneNumber);
    if (await canLaunchUrl(phoneUri)) {
      await launchUrl(phoneUri);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không thể gọi số: $phoneNumber. Vui lòng thử lại.')),
      );
    }
  }

  // Hàm nhắn tin (Sử dụng URL Launcher - chỉ là placeholder cho ứng dụng thực)
  void _messageOwner(String authorId) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Chức năng nhắn tin đang được phát triển.')),
    );
  }
  void _navigateToContractPage() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => ContractPage(post: widget.post),
      ),
    );
  }
  // Widget hiển thị chi tiết giá/tiện ích
  Widget _buildPriceRow(String label, double price, String status, {String unit = ''}) {
    String valueText;
    Color color;

    if (status == 'free') {
      valueText = 'Miễn phí';
      color = Colors.green;
    } else {
      valueText = _formatCurrency(price);
      color = Colors.red.shade600;
      if (unit.isNotEmpty) {
        // Loại bỏ ' VND' ở cuối để thêm đơn vị
        valueText = valueText.replaceAll(' VND', '');
        valueText = '$valueText/$unit VND';
      }
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
          Flexible(
            child: Text(
                valueText,
                textAlign: TextAlign.right,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: color)),
          ),
        ],
      ),
    );
  }

  // Widget băng chuyền ảnh
  Widget _buildImageCarousel(BuildContext context) {
    if (widget.post.imageUrls.isEmpty) {
      return Container(
        height: 250,
        color: Colors.grey.shade200,
        child: const Center(
          child: Text('Không có hình ảnh'),
        ),
      );
    }

    final totalImages = widget.post.imageUrls.length;

    return Stack(
      children: [
        // PageView cho phép vuốt ảnh
        SizedBox( // Sử dụng SizedBox thay cho Container
          height: 250,
          child: PageView.builder(
            itemCount: totalImages,
            onPageChanged: (index) {
              setState(() {
                _currentPage = index;
              });
            },
            itemBuilder: (context, index) {
              return Image.network(
                widget.post.imageUrls[index],
                fit: BoxFit.cover,
                width: double.infinity,
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return Center(
                    child: CircularProgressIndicator(
                      value: loadingProgress.expectedTotalBytes != null
                          ? loadingProgress.cumulativeBytesLoaded / loadingProgress.expectedTotalBytes!
                          : null,
                    ),
                  );
                },
                errorBuilder: (context, error, stackTrace) => Container(
                  color: Colors.grey.shade300,
                  child: const Center(
                    child: Icon(Icons.broken_image, size: 50, color: Colors.grey),
                  ),
                ),
              );
            },
          ),
        ),

        // Chỉ báo (Dots indicator)
        Positioned(
          bottom: 10,
          left: 0,
          right: 0,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(totalImages, (index) {
              return Container(
                width: 8.0,
                height: 8.0,
                margin: const EdgeInsets.symmetric(horizontal: 4.0),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _currentPage == index
                      ? Colors.white // Ảnh hiện tại
                      : Colors.white54.withOpacity(0.5), // Ảnh khác
                ),
              );
            }),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    // Giả định số điện thoại của chủ cho thuê là 0901234567 (cần lấy từ Firestore theo authorId)
    // Trong ứng dụng thực tế, bạn cần Fetch số điện thoại từ Firestore dựa trên widget.post.authorId
    const String dummyPhoneNumber = '0901234567';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Chi Tiết Bài Đăng'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
      ),
      body: Stack(
        children: [
          // Nội dung chính của bài đăng
          SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 100), // Để tạo khoảng trống cho nút cố định
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Hình ảnh (SỬ DỤNG CAROUSEL MỚI)
                _buildImageCarousel(context),

                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Tiêu đề
                      Text(
                        widget.post.title,
                        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      // Giá thuê nổi bật
                      Text(
                        _formatCurrency(widget.post.rentPrice),
                        style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: Colors.red.shade700),
                      ),
                      const Divider(height: 30),

                      // Mô tả
                      const Text('Mô tả chi tiết', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.indigo)),
                      const SizedBox(height: 8),
                      Text(widget.post.description, style: const TextStyle(fontSize: 16)),
                      const Divider(height: 30),

                      // Chi tiết giá cả & Tiện ích
                      const Text('Chi phí & Tiện ích', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.indigo)),
                      const SizedBox(height: 10),

                      // Tiền nhà (Đã hiển thị ở trên, có thể lặp lại ở đây nếu muốn)
                      _buildPriceRow('1. Giá Thuê (Tháng)', widget.post.rentPrice, 'priced'),
                      // Đã cập nhật để hiển thị đơn vị VND/kWh và VND/người/m³
                      _buildPriceRow('2. Tiền Điện', widget.post.electricityPrice, 'priced', unit: 'kWh'),
                      _buildPriceRow('3. Tiền Nước', widget.post.waterPrice, 'priced', unit: 'người/m³'),

                      // Dịch vụ tùy chọn
                      _buildPriceRow('4. Tiền Giữ xe', widget.post.parkingPrice, widget.post.parkingStatus),
                      _buildPriceRow('5. Tiền Rác', widget.post.garbagePrice, widget.post.garbageStatus),
                      _buildPriceRow('6. Tiền WiFi', widget.post.wifiPrice, widget.post.wifiStatus),

                      const SizedBox(height: 20),
                      Text('ID Người Đăng: ${widget.post.authorId}', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                      Text('Đăng lúc: ${DateFormat('HH:mm dd/MM/yyyy').format(widget.post.timestamp.toDate())}', style: const TextStyle(fontSize: 12, color: Colors.grey)),

                    ],
                  ),
                ),
              ],
            ),
          ),

          // Thanh chứa nút Nhắn tin và Thuê phòng (Cố định ở dưới cùng)
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 10,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: Row(
                children: [
                  // Nút Nhắn tin
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _messageOwner(widget.post.authorId),
                      icon: const Icon(Icons.message),
                      label: const Text('Nhắn Tin', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.indigo,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  // Nút Thuê phòng (Hành động chính)
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _navigateToContractPage,
                      icon: const Icon(Icons.key), // Icon chìa khóa (thuê/chủ chốt)
                      label: const Text('Thuê Phòng', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red.shade600, // Màu đỏ nổi bật
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}