import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../model/contract_model.dart';
import 'view_pdf.dart';

class ContractListPage extends StatelessWidget {
  const ContractListPage({super.key});

  // --- HÀM XỬ LÝ: NGƯỜI THUÊ GỬI YÊU CẦU HỦY ---
  Future<void> _requestCancelByTenant(BuildContext context, String contractId) async {
    try {
      await FirebaseFirestore.instance
          .collection('artifacts')
          .doc('default-app-id')
          .collection('contracts')
          .doc(contractId)
          .update({
            'status': 'pending_cancellation', // Trạng thái chờ chủ nhà duyệt
            'cancelRequestedBy': 'tenant',
          });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Đã gửi yêu cầu hủy. Vui lòng chờ chủ nhà xác nhận.")),
      );
    } catch (e) {
      print("Lỗi: $e");
    }
  }

  // --- HÀM XỬ LÝ: CHỦ NHÀ XÁC NHẬN HỦY ---
  Future<void> _confirmCancelByLandlord(BuildContext context, ContractModel contract) async {
    try {
      await FirebaseFirestore.instance
          .collection('artifacts')
          .doc('default-app-id')
          .collection('contracts')
          .doc(contract.id)
          .update({
            'status': 'cancelled', // Chính thức hủy
            'confirmedCancelAt': FieldValue.serverTimestamp(),
          });

      // Mở lại bài đăng cho người khác thuê (Giả sử bạn có trường postId)
      // await FirebaseFirestore.instance.collection('posts').doc(contract.postId).update({'isRented': false});

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Hợp đồng đã được hủy chính thức.")),
      );
    } catch (e) {
      print("Lỗi: $e");
    }
  }

  // --- DIALOG CẢNH BÁO CHO NGƯỜI THUÊ ---
  void _showTenantCancelDialog(BuildContext context, ContractModel contract) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Yêu cầu hủy hợp đồng"),
        content: const Text("Bạn muốn gửi yêu cầu hủy hợp đồng này? Yêu cầu này cần được Chủ nhà xác nhận để có hiệu lực."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Quay lại")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              _requestCancelByTenant(context, contract.id);
              Navigator.pop(context);
            },
            child: const Text("Gửi yêu cầu"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return const Scaffold(body: Center(child: Text("Cần đăng nhập")));

    final currentUserId = currentUser.uid;

    return Scaffold(
      appBar: AppBar(title: const Text('Hợp đồng của tôi'), backgroundColor: Colors.green),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('artifacts')
            .doc('default-app-id')
            .collection('contracts')
            .where(Filter.or(
              Filter('tenantId', isEqualTo: currentUserId),
              Filter('landlordId', isEqualTo: currentUserId),
            ))
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

          final contracts = snapshot.data!.docs.map((doc) => ContractModel.fromFirestore(doc)).toList();

          return ListView.builder(
            padding: const EdgeInsets.all(8),
            itemCount: contracts.length,
            itemBuilder: (context, index) {
              final contract = contracts[index];
              final isLandlord = contract.landlordId == currentUserId;
              
              // Kiểm tra trạng thái chờ hủy
              final isWaitingCancel = contract.status == 'pending_cancellation';

              return Card(
                color: isWaitingCancel ? Colors.red.shade50 : Colors.white,
                child: ListTile(
                  title: Text('${contract.tenantName} - ${contract.location}'),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(isLandlord ? 'Vai trò: Chủ nhà' : 'Vai trò: Người thuê'),
                      if (isWaitingCancel)
                        const Text('⚠️ TRẠNG THÁI: Đang chờ xác nhận hủy', 
                          style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 12)),
                    ],
                  ),
                  trailing: _buildTrailingWidget(context, isLandlord, isWaitingCancel, contract),
                  onTap: () {
                     Navigator.of(context).push(MaterialPageRoute(
                        builder: (context) => ViewPdfPage(pdfBase64: contract.pdfContentBase64, contractId: contract.id)));
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }

  // --- HÀM HIỂN THỊ NÚT BẤM THEO PHÂN QUYỀN ---
  Widget _buildTrailingWidget(BuildContext context, bool isLandlord, bool isWaitingCancel, ContractModel contract) {
    if (isLandlord && isWaitingCancel) {
      // CHỦ NHÀ: Thấy nút xác nhận hủy khi có yêu cầu
      return ElevatedButton(
        style: ElevatedButton.styleFrom(backgroundColor: Colors.orange, foregroundColor: Colors.white),
        onPressed: () => _confirmCancelByLandlord(context, contract),
        child: const Text("Xác nhận hủy"),
      );
    } else if (!isLandlord && !isWaitingCancel && contract.status != 'cancelled') {
      // NGƯỜI THUÊ: Thấy nút chấm than để gửi yêu cầu hủy
      return IconButton(
        icon: const Icon(Icons.report_problem, color: Colors.orange),
        onPressed: () => _showTenantCancelDialog(context, contract),
      );
    }
    
    // Nếu đã hủy xong hoặc không có yêu cầu
    return contract.status == 'cancelled' 
      ? const Icon(Icons.check_circle, color: Colors.grey) 
      : const Icon(Icons.chevron_right);
  }
}