import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:nhatro/model/check_in_model.dart';

class ContractService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // 1. Logic Hủy hợp đồng
  Future<void> cancelContract(String contractId, String postId, bool isOwnerFault) async {
    try {
      // Cập nhật trạng thái hợp đồng
      await _db.collection('artifacts').doc('default-app-id')
          .collection('contracts').doc(contractId).update({
        'status': 'cancelled',
        'cancelDate': FieldValue.serverTimestamp(),
        'isOwnerFault': isOwnerFault, // Hủy do lỗi chủ nhà hay không
      });

      // Nếu hủy, mở lại bài đăng cho người khác thuê
      await _db.collection('posts').doc(postId).update({'isRented': false});
      
      print("Hợp đồng đã được hủy thành công.");
    } catch (e) {
      print("Lỗi khi hủy hợp đồng: $e");
    }
  }

  // 2. Lưu Nhật ký bàn giao
  Future<void> saveCheckInLog(CheckInLog log) async {
    await _db.collection('check_in_logs').add(log.toMap());
  }
}