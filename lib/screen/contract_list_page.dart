
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../chat/chat_page.dart';
import '../model/contract_model.dart';
import '../contract/ContractService.dart';
import 'view_pdf.dart';

class ContractListPage extends StatelessWidget {
  const ContractListPage({super.key});

  FirebaseFirestore get _db => FirebaseFirestore.instance;

  // ================== HÀM HỖ TRỢ CHUYỂN SỐ ==================
  double parseDeposit(dynamic value, {double fallback = 0.0}) {
    if (value == null) return fallback;
    if (value is num) return value.toDouble();
    if (value is String) {
      return double.tryParse(value.replaceAll(',', '')) ?? fallback;
    }
    return fallback;
  }

  // ================== TENANT: GỬI YÊU CẦU HỦY ==================
  Future<void> _requestCancel(
    BuildContext context,
    String contractId,
  ) async {
    final controller = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Yêu cầu hủy hợp đồng"),
        content: TextField(
          controller: controller,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: "Nhập lý do hủy hợp đồng",
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("Hủy"),
          ),
          ElevatedButton(
            onPressed: () {
              if (controller.text.trim().isEmpty) return;
              Navigator.pop(context, true);
            },
            child: const Text("Gửi yêu cầu"),
          ),
        ],
      ),
    );

    if (ok != true) return;

    await ContractService().requestCancelContract(
      contractId: contractId,
      reason: controller.text.trim(),
    );

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("⏳ Đã gửi yêu cầu hủy, chờ chủ trọ phản hồi"),
        ),
      );
    }
  }
  // Mở chat với chủ trọ nếu đã có cuộc trò chuyện
  Future<void> _openExistingChatWithLandlord(BuildContext context, ContractModel contract) async {
    final currentUser = FirebaseAuth.instance.currentUser;
    final landlordId = contract.landlordId;
    if (currentUser == null || landlordId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không thể mở chat: thiếu thông tin người dùng hoặc chủ trọ.')),
      );
      return;
    }

    // Tìm chatId đã tồn tại giữa tenant và landlord (theo chuẩn contractId_userId)
    final chatId = '${contract.id}_${currentUser.uid}';
    final chatRef = FirebaseFirestore.instance.collection('chats').doc(chatId);
    final doc = await chatRef.get();
    if (!doc.exists) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Chưa có cuộc trò chuyện nào với chủ trọ cho hợp đồng này.')), 
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatPage(
          chatId: chatId,
          ownerId: landlordId,
        ),
      ),
    );
  }
  // ================== LANDLORD: XEM YÊU CẦU ==================
  Future<void> _handleCancelByLandlord(
    BuildContext context,
    ContractModel contract,
  ) async {
    final reason = contract.cancelRequest?['reason'] ?? '';

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Yêu cầu hủy hợp đồng"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Lý do người thuê:",
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(reason),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _rejectCancel(context, contract.id);
            },
            child: const Text("Từ chối", style: TextStyle(color: Colors.red)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _approveCancel(context, contract);
            },
            child: const Text("Đồng ý hủy"),
          ),
        ],
      ),
    );
  }

  // ================== LANDLORD: ĐỒNG Ý HỦY → HOÀN TIỀN ==================
  Future<void> _approveCancel(
    BuildContext context,
    ContractModel contract,
  ) async {
    final snap = await _db
        .collection('artifacts')
        .doc('default-app-id')
        .collection('contracts')
        .doc(contract.id)
        .get();

    final data = snap.data();
    if (data == null) return;

    final tenantId = data['tenantId'];
    final landlordId = data['landlordId'];
    final deposit = parseDeposit(data['deposit']);

    // 1. Cập nhật trạng thái hợp đồng
    await _db
        .collection('artifacts')
        .doc('default-app-id')
        .collection('contracts')
        .doc(contract.id)
        .update({
      'status': 'cancelled',
      'cancelRequest.status': 'approved',
      'cancelRequest.resolvedAt': FieldValue.serverTimestamp(),
    });

    // 2. Hoàn tiền cọc về ví tenant
    if (tenantId != null && deposit > 0) {
      final userDoc = _db
          .collection('artifacts')
          .doc('default-app-id')
          .collection('users')
          .doc(tenantId)
          .collection('user_profile')
          .doc('details');

      final userSnap = await userDoc.get();
      final currentBalance = parseDeposit(userSnap.data()?['balance'], fallback: 0.0);

      await userDoc.set({
        'balance': currentBalance + deposit,
      }, SetOptions(merge: true));
    }

    // 3. Trừ tiền cọc khỏi ví landlord
    if (landlordId != null && deposit > 0) {
      final landlordDoc = _db
          .collection('artifacts')
          .doc('default-app-id')
          .collection('users')
          .doc(landlordId)
          .collection('user_profile')
          .doc('details');

      final landlordSnap = await landlordDoc.get();
      final landlordBalance = parseDeposit(landlordSnap.data()?['balance'], fallback: 0.0);

      await landlordDoc.set({
        'balance': landlordBalance - deposit >= 0 ? landlordBalance - deposit : 0,
      }, SetOptions(merge: true));
    }

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            "✅ Đã hủy hợp đồng và hoàn ${deposit.toStringAsFixed(0)} VND vào ví",
          ),
        ),
      );
    }
  }

  // ================== LANDLORD: TỪ CHỐI + NHẬP LÝ DO ==================
  Future<void> _rejectCancel(
    BuildContext context,
    String contractId,
  ) async {
    final controller = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Từ chối hủy hợp đồng"),
        content: TextField(
          controller: controller,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: "Nhập lý do từ chối",
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("Hủy"),
          ),
          ElevatedButton(
            onPressed: () {
              if (controller.text.trim().isEmpty) return;
              Navigator.pop(context, true);
            },
            child: const Text("Xác nhận"),
          ),
        ],
      ),
    );

    if (ok != true) return;

    await ContractService().rejectCancellation(
      contractId: contractId,
      ownerReason: controller.text.trim(),
    );

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("❌ Đã từ chối yêu cầu hủy"),
        ),
      );
    }
  }

  // ================== TENANT: XEM LÝ DO TỪ CHỐI ==================
  Future<void> _showRejectReason(
    BuildContext context,
    ContractModel contract,
  ) async {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
        contentPadding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        title: Row(
          children: [
            CircleAvatar(
              backgroundColor: Colors.red.shade50,
              child: const Icon(Icons.cancel, color: Colors.red, size: 28),
              radius: 24,
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                "Yêu cầu hủy bị từ chối",
                style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 18),
                maxLines: 2,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),
            const Text(
              "Lý do từ chối",
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.black87),
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Color(0xFFf8d7da),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.red.shade100),
              ),
              child: Text(
                contract.rejectReason ?? 'Không có lý do',
                style: const TextStyle(fontSize: 16, color: Colors.red, fontWeight: FontWeight.w500),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue.shade50,
                      foregroundColor: Colors.blue,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    icon: const Icon(Icons.chat, color: Colors.blue),
                    onPressed: () async {
                      Navigator.pop(context);
                      await _openExistingChatWithLandlord(context, contract);
                    },
                    label: const Text("Chat với chủ trọ để đàm phán", style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    icon: const Icon(Icons.warning, color: Colors.white),
                    onPressed: () {
                      Navigator.pop(context);
                      _acceptViolation(context, contract);
                    },
                    label: const Text("Chấp nhận (Mất tiền cọc)", style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  // ================== TENANT: CHẤP NHẬN VI PHẠM ==================
  Future<void> _acceptViolation(
    BuildContext context,
    ContractModel contract,
  ) async {
    final snap = await _db
        .collection('artifacts')
        .doc('default-app-id')
        .collection('contracts')
        .doc(contract.id)
        .get();

    final data = snap.data()!;
    final deposit = parseDeposit(data['deposit']);
    final tenantId = FirebaseAuth.instance.currentUser!.uid;

    final userDoc = _db
        .collection('artifacts')
        .doc('default-app-id')
        .collection('users')
        .doc(tenantId)
        .collection('user_profile')
        .doc('details');

    final userSnap = await userDoc.get();
    final currentBalance = parseDeposit(userSnap.data()?['balance'], fallback: 0.0);

    await userDoc.set({
      'balance': currentBalance - deposit >= 0 ? currentBalance - deposit : 0,
    }, SetOptions(merge: true));

    await _db
        .collection('artifacts')
        .doc('default-app-id')
        .collection('contracts')
        .doc(contract.id)
        .update({
      'status': 'violation_confirmed',
      'cancelRequest.status': 'confirmed_violation',
      'cancelRequest.resolvedAt': FieldValue.serverTimestamp(),
    });

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("⚠️ Bạn đã chấp nhận vi phạm và mất tiền cọc"),
        ),
      );
    }
  }

  // ================== UI ==================
  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return const Scaffold(body: Center(child: Text("Cần đăng nhập")));
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text("Hợp đồng của tôi", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20)),
        backgroundColor: Colors.white,
        elevation: 1,
        foregroundColor: Colors.black,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: _db
            .collection('artifacts')
            .doc('default-app-id')
            .collection('contracts')
            .where(Filter.or(
              Filter('tenantId', isEqualTo: user.uid),
              Filter('landlordId', isEqualTo: user.uid),
            ))
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final contracts = snapshot.data!.docs
              .map((e) => ContractModel.fromFirestore(e))
              .toList();

          if (contracts.isEmpty) {
            return const Center(child: Text("Chưa có hợp đồng"));
          }

          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: contracts.length,
            itemBuilder: (_, i) {
              final c = contracts[i];
              final isLandlord = c.landlordId == user.uid;

              return Card(
                margin: const EdgeInsets.symmetric(vertical: 8),
                elevation: 2,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ViewPdfPage(
                          pdfBase64: c.pdfContentBase64,
                          contractId: c.id,
                        ),
                      ),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    c.tenantName,
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    c.location,
                                    style: const TextStyle(fontSize: 14, color: Colors.grey),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            _buildStatusBadge(c.status),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              "Tiền thuê: ${c.rentPrice.toStringAsFixed(0)} VND",
                              style: const TextStyle(fontSize: 13, color: Colors.black87),
                            ),
                            _buildAction(context, c, isLandlord),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  // ================== ACTION ==================
  Widget _buildStatusBadge(String status) {
    late Color bgColor;
    late Color textColor;
    late String statusText;

    switch (status.toLowerCase()) {
      case 'active':
        bgColor = Colors.green.shade50;
        textColor = Colors.green;
        statusText = 'Đang hoạt động';
        break;
      case 'cancelled':
        bgColor = Colors.red.shade50;
        textColor = Colors.red;
        statusText = 'Đã hủy';
        break;
      case 'pending_cancellation':
        bgColor = Colors.orange.shade50;
        textColor = Colors.orange;
        statusText = 'Chờ duyệt hủy';
        break;
      case 'violation_pending':
        bgColor = Colors.red.shade100;
        textColor = Colors.red.shade700;
        statusText = 'Vi phạm chờ xử lý';
        break;
      case 'violation_confirmed':
        bgColor = Colors.red.shade50;
        textColor = Colors.red;
        statusText = 'Vi phạm xác nhận';
        break;
      default:
        bgColor = Colors.grey.shade100;
        textColor = Colors.grey;
        statusText = status;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: textColor, width: 1),
      ),
      child: Text(
        statusText,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: textColor,
        ),
      ),
    );
  }

  Widget _buildAction(
      BuildContext context, ContractModel c, bool isLandlord) {
    // CHỦ TRỌ
    if (isLandlord && c.status == 'pending_cancellation') {
      return ElevatedButton(
        onPressed: () => _handleCancelByLandlord(context, c),
        child: const Text("Xem yêu cầu"),
      );
    }

    // NGƯỜI THUÊ - BỊ TỪ CHỐI
    if (!isLandlord && c.status == 'violation_pending') {
      return ElevatedButton(
        style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
        onPressed: () => _showRejectReason(context, c),
        child: const Text("Xem lý do"),
      );
    }

    // NGƯỜI THUÊ - ĐANG HOẠT ĐỘNG
    if (!isLandlord && c.status == 'active') {
      return IconButton(
        icon: const Icon(Icons.warning, color: Colors.orange),
        onPressed: () => _requestCancel(context, c.id),
      );
    }

    return const Icon(Icons.chevron_right);
  }
}
