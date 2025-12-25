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
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Đã gửi yêu cầu hủy. Vui lòng chờ chủ nhà xác nhận.")),
        );
      }
    } catch (e) {
      debugPrint("Lỗi gửi yêu cầu hủy: $e");
    }
  }

  // --- HÀM XỬ LÝ: CHỦ NHÀ XÁC NHẬN HỦY ---
  Future<void> _confirmCancelByLandlord(BuildContext context, ContractModel contract) async {
    // Hiển thị hộp thoại xác nhận trước khi hủy chính thức
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: const Text("Xác nhận hủy"),
        content: Text("Bạn có chắc chắn muốn xác nhận hủy hợp đồng này với ${contract.tenantName}?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("Quay lại", style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text("Xác nhận hủy"),
          ),
        ],
      ),
    );

    if (confirm == true) {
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

        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Hợp đồng đã được hủy chính thức.")),
          );
        }
      } catch (e) {
        debugPrint("Lỗi xác nhận hủy: $e");
      }
    }
  }

  // --- DIALOG CẢNH BÁO CHO NGƯỜI THUÊ ---
  void _showTenantCancelDialog(BuildContext context, ContractModel contract) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: const Text("Yêu cầu hủy hợp đồng"),
        content: const Text("Yêu cầu này cần được Chủ nhà xác nhận để có hiệu lực."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Quay lại")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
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
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: const Text('Hợp đồng của tôi', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.green,
        elevation: 0,
      ),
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
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text("Chưa có hợp đồng nào."));
          }

          final contracts = snapshot.data!.docs.map((doc) => ContractModel.fromFirestore(doc)).toList();

          return ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            itemCount: contracts.length,
            itemBuilder: (context, index) {
              final contract = contracts[index];
              final isLandlord = contract.landlordId == currentUserId;
              final isWaitingCancel = contract.status == 'pending_cancellation'; // Kiểm tra trạng thái chờ hủy
              final isCancelled = contract.status == 'cancelled';

              return Card(
                elevation: 2,
                margin: const EdgeInsets.only(bottom: 12), // Sử dụng margin dương để tránh lỗi
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                color: isWaitingCancel ? Colors.red.shade50 : (isCancelled ? Colors.grey.shade100 : Colors.white),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  title: Text(
                    '${contract.tenantName} - ${contract.location}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 4),
                      Text(isLandlord ? 'Vai trò: Chủ nhà' : 'Vai trò: Người thuê', style: const TextStyle(fontSize: 13)),
                      if (isWaitingCancel)
                        const Padding(
                          padding: EdgeInsets.only(top: 4),
                          child: Text(
                            '⚠️ TRẠNG THÁI: Đang chờ xác nhận hủy',
                            style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 12),
                          ),
                        ),
                      if (isCancelled)
                        const Text('● Trạng thái: Đã hủy', style: TextStyle(color: Colors.grey, fontSize: 12)),
                    ],
                  ),
                  trailing: _buildTrailingWidget(context, isLandlord, isWaitingCancel, contract),
                  onTap: () {
                    Navigator.of(context).push(MaterialPageRoute(
                        builder: (context) => ViewPdfPage(
                            pdfBase64: contract.pdfContentBase64,
                            contractId: contract.id)));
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
    // 1. Nếu là chủ nhà và có yêu cầu hủy -> Hiện nút xác nhận
    if (isLandlord && isWaitingCancel) {
      return ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.orange,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          padding: const EdgeInsets.symmetric(horizontal: 8),
        ),
        onPressed: () => _confirmCancelByLandlord(context, contract),
        child: const Text("Xác nhận hủy", style: TextStyle(fontSize: 11)),
      );
    } 
    
    // 2. Nếu là người thuê và hợp đồng đang bình thường -> Hiện nút gửi yêu cầu hủy
    if (!isLandlord && contract.status != 'pending_cancellation' && contract.status != 'cancelled') {
      return IconButton(
        icon: const Icon(Icons.report_problem, color: Colors.orange),
        onPressed: () => _showTenantCancelDialog(context, contract),
      );
    }
    
    // 3. Các trường hợp khác
    if (contract.status == 'cancelled') {
      return const Icon(Icons.cancel, color: Colors.grey);
    }
    
    return const Icon(Icons.chevron_right);
  }
}