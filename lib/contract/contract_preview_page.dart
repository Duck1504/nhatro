import 'dart:typed_data';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:signature/signature.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../model/post_model.dart';
import 'contract_pdf_generator.dart';

class ContractPreviewPage extends StatefulWidget {
  final PostModel post;
  final Map<String, dynamic> tenantData;

  const ContractPreviewPage({
    super.key,
    required this.post,
    required this.tenantData,
  });

  @override
  State<ContractPreviewPage> createState() => _ContractPreviewPageState();
}
  const String ADMIN_UID = '6Bjn7qI0jBfNY4O8hyfsJeOV61K2';

class _ContractPreviewPageState extends State<ContractPreviewPage> {
  late final SignatureController _controller;
  Uint8List? _signatureBytes;

  final Color primaryColor = const Color(0xFF1E88E5);

  @override
  void initState() {
    super.initState();
    _controller = SignatureController(
      penStrokeWidth: 4,
      penColor: Colors.black,
      exportBackgroundColor: Colors.white,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _formatCurrency(double amount) {
    final formatter = NumberFormat('#,##0', 'vi_VN');
    return formatter.format(amount);
  }

  // Hàm mới: Cập nhật trạng thái của bài đăng trên Firestore
  Future<void> _updatePostStatus(String postId) async {
    final FirebaseFirestore db = FirebaseFirestore.instance;

    // Giả định Collection của các bài đăng là 'posts'
    await db.collection('posts').doc(postId).update({
      'isRented': true, // Đánh dấu là đã thuê
      'status': 'Rented',
      'rentedDate': FieldValue.serverTimestamp(), // Lưu thời gian thuê
    });
  }

  Future<void> _handleSaveSignature() async {
    if (_controller.isNotEmpty) {
      final bytes = await _controller.toPngBytes();

      if (bytes != null) {
        setState(() {
          _signatureBytes = bytes;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã lưu chữ ký thành công!')),
        );
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng ký tên trước.')),
      );
    }
  }

  void _createPdf() async {
    if (_signatureBytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng ký tên trước khi tạo Hợp đồng.')),
      );
      return;
    }

    // Hiển thị thanh loading khi đang xử lý
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Đang tạo hợp đồng và cập nhật trạng thái bài đăng...'),
        duration: Duration(seconds: 10),
      ),
    );

    try {
      final generator = ContractPdfGenerator(
        post: widget.post,
        tenantData: widget.tenantData,
        signatureBytes: _signatureBytes,
      );

      // 1. Tạo PDF và lưu Metadata (Không lưu biến path)
      await generator.generate();

      // 2. CẬP NHẬT TRẠNG THÁI BÀI ĐĂNG (Ẩn bài đăng)
      await _updatePostStatus(widget.post.id);

      // 3. Trừ tiền cọc từ tài khoản người thuê và cộng vào tài khoản admin
      final deposit = widget.tenantData['deposit'] as double? ?? 0.0;
      final currentUser = FirebaseAuth.instance.currentUser;
      final db = FirebaseFirestore.instance;

      // Trừ tiền người thuê
      final userProfileDoc = db.collection('artifacts')
        .doc('default-app-id')
        .collection('users')
        .doc(currentUser!.uid)
        .collection('user_profile')
        .doc('details');
      final userProfileSnap = await userProfileDoc.get();
      double userBalance = 0.0;
      if (userProfileSnap.exists && userProfileSnap.data() != null && userProfileSnap.data()!['balance'] != null) {
        userBalance = (userProfileSnap.data()!['balance'] as num).toDouble();
      }
      await userProfileDoc.set({
        'balance': userBalance - deposit,
      }, SetOptions(merge: true));

      // Cộng tiền cho admin
      final adminProfileDoc = FirebaseFirestore.instance
    .collection('artifacts')
    .doc('default-app-id')
    .collection('users')
    .doc(ADMIN_UID)
    .collection('user_profile')
    .doc('details');

final adminSnap = await adminProfileDoc.get();

double adminBalance = 0;
if (adminSnap.exists && adminSnap.data()?['balance'] != null) {
  adminBalance = (adminSnap.data()!['balance'] as num).toDouble();
}

await adminProfileDoc.set({
  'balance': adminBalance + deposit,
}, SetOptions(merge: true));

      if (mounted) {
        // 4. Xóa thông báo loading
        ScaffoldMessenger.of(context).removeCurrentSnackBar();

        // 5. HIỂN THỊ THÀNH CÔNG VÀ QUAY VỀ MÀN HÌNH TRƯỚC
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Thuê thành công, tiền cọc đã chuyển vào ví trung gian.'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 4),
          ),
        );
        
        Navigator.popUntil(context, (route) => route.isFirst);
      }
    } catch (e) {
      if (mounted) {
        // Xóa thông báo loading và hiển thị lỗi
        ScaffoldMessenger.of(context).removeCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ Lỗi: Không thể hoàn tất hợp đồng và cập nhật trạng thái. ($e)'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // Các hàm helper khác (_buildCostSummary, _buildInfoRow, v.v...) giữ nguyên

  Widget _buildCostSummary() {
    final rentPrice = widget.post.rentPrice;
    final electricityPrice = widget.post.electricityPrice;
    final waterPrice = widget.post.waterPrice;
    final deposit = widget.tenantData['deposit'] as double;
    final numVehicles = widget.tenantData['numVehicles'] as int;

    double parkingCostTotal = 0;
    if (widget.post.parkingStatus.toLowerCase() == 'priced') {
      parkingCostTotal = widget.post.parkingPrice * numVehicles;
    }
    final double garbageCost = widget.post.garbageStatus.toLowerCase() == 'priced' ? widget.post.garbagePrice : 0.0;
    final double wifiCost = widget.post.wifiStatus.toLowerCase() == 'priced' ? widget.post.wifiPrice : 0.0;

    final totalFixedServiceFee = parkingCostTotal + garbageCost + wifiCost;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildInfoRow('Giá Thuê:', '${_formatCurrency(rentPrice)} VNĐ/tháng', Colors.green),
        _buildInfoRow('Tiền Đặt Cọc:', '${_formatCurrency(deposit)} VNĐ', Colors.redAccent),
        const Divider(color: Colors.black38),
        _buildInfoRow('Giá Điện:', '${_formatCurrency(electricityPrice)} VNĐ/kWh', Colors.orange),
        _buildInfoRow('Giá Nước:', '${_formatCurrency(waterPrice)} VNĐ/khối', Colors.blue),
        _buildServiceInfoRow('Phí Rác:', widget.post.garbageStatus, widget.post.garbagePrice, 'VNĐ/tháng'),
        _buildServiceInfoRow('Phí WiFi:', widget.post.wifiStatus, widget.post.wifiPrice, 'VNĐ/tháng'),
        _buildInfoRow(
            'Phí Giữ Xe (${numVehicles} xe):',
            widget.post.parkingStatus.toLowerCase() == 'priced'
                ? '${_formatCurrency(parkingCostTotal)} VNĐ/tháng'
                : '(${widget.post.parkingStatus.toUpperCase()})',
            Colors.purple
        ),
        const Divider(color: Colors.black38, thickness: 2, height: 20),
        _buildInfoRow(
            'TỔNG PHÍ DỊCH VỤ:',
            '${_formatCurrency(totalFixedServiceFee)} VNĐ/tháng',
            primaryColor,
            isBold: true
        ),
      ],
    );
  }

  Widget _buildInfoRow(String label, String value, Color color, {bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Label (Nhãn): Chiếm chiều rộng tự nhiên
          Text(
            label,
            style: TextStyle(
              fontSize: 16,
              fontWeight: isBold ? FontWeight.bold : FontWeight.w500,
              color: Colors.black87,
            ),
          ),

          // 2. Spacer: Đẩy nội dung ra mép phải
          const Spacer(),

          // 3. Value (Giá trị): Đặt trong Flexible để giới hạn chiều rộng
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right, // Căn phải cho số tiền
              overflow: TextOverflow.ellipsis, // Cắt bớt nếu vẫn quá dài
              style: TextStyle(
                fontSize: 16,
                fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildServiceInfoRow(String label, String status, double price, String unit) {
    String value;
    Color color;
    final statusLower = status.toLowerCase();

    if (statusLower == 'free') {
      value = 'Miễn phí';
      color = Colors.lightGreen;
    } else if (statusLower == 'included') {
      value = 'Đã bao gồm';
      color = Colors.brown;
    } else { // priced
      value = '${_formatCurrency(price)} $unit';
      color = Colors.pink;
    }

    return _buildInfoRow(label, value, color);
  }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Xem trước & Ký Hợp đồng'),
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            // --- TÓM TẮT DỮ LIỆU ---
            const Text(
              'Tóm Tắt Dữ Liệu Hợp Đồng:',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.black87),
            ),
            const Divider(height: 25, thickness: 2),

            // Dùng Flexible layout cho các dòng có thể dài
            Text('Địa chỉ thuê: ${widget.post.location}', style: const TextStyle(fontSize: 16)),
            Text('Thời hạn thuê: ${widget.tenantData['duration']} tháng', style: const TextStyle(fontSize: 16)),
            const SizedBox(height: 15),

            _buildCostSummary(),

            const SizedBox(height: 30),
            // --- KHU VỰC KÝ TÊN ---
            Text(
              'Chữ ký Người thuê (${widget.tenantData['name']})',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.black87),
            ),
            const Divider(height: 15, thickness: 2),

            // Bảng chữ ký (Signature Widget)
            Container(
              decoration: BoxDecoration(
                border: Border.all(color: primaryColor.withOpacity(0.5), width: 2),
                borderRadius: BorderRadius.circular(10),
              ),
              height: 200,
              child: Signature(
                controller: _controller,
                backgroundColor: Colors.white,
              ),
            ),

            const SizedBox(height: 10),

            // Nút điều khiển chữ ký
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                OutlinedButton.icon(
                  onPressed: () {
                    _controller.clear();
                    setState(() {
                      _signatureBytes = null;
                    });
                  },
                  icon: const Icon(Icons.clear, color: Colors.red),
                  label: const Text('Xóa chữ ký'),
                ),
                const SizedBox(width: 10),
                ElevatedButton.icon(
                  onPressed: _handleSaveSignature,
                  icon: const Icon(Icons.check),
                  label: const Text('Xác nhận chữ ký'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 40),

            // Nút Tạo PDF
            ElevatedButton.icon(
              onPressed: _createPdf,
              icon: const Icon(Icons.picture_as_pdf),
              label: const Text(
                'TẠO VÀ XUẤT FILE PDF HỢP ĐỒNG',
                style: TextStyle(fontSize: 18),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryColor,
                foregroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 60),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}