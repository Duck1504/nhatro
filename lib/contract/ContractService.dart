import 'package:cloud_firestore/cloud_firestore.dart';

class ContractService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // ===============================
  // 1. NGƯỜI THUÊ GỬI YÊU CẦU HỦY
  // ===============================
  Future<void> requestCancelContract({
    required String contractId,
    required String reason,
  }) async {
    await _db
        .collection('artifacts')
        .doc('default-app-id')
        .collection('contracts')
        .doc(contractId)
        .update({
      'status': 'pending_cancellation',
      'cancelRequest': {
        'status': 'requested',
        'reason': reason,
        'requestedAt': FieldValue.serverTimestamp(),
      }
    });
  }

  // ==================================
  // 2. CHỦ TRỌ ĐỒNG Ý HỦY (KHÔNG VI PHẠM)
  // ==================================
  Future<void> approveCancellation({
    required String contractId,
    required String postId,
    required double deposit,
    required String tenantId,
  }) async {
    final batch = _db.batch();

    final contractRef = _db
        .collection('artifacts')
        .doc('default-app-id')
        .collection('contracts')
        .doc(contractId);

    final tenantWallet = _db
        .collection('artifacts')
        .doc('default-app-id')
        .collection('users')
        .doc(tenantId)
        .collection('user_profile')
        .doc('details');

    final postRef = _db.collection('posts').doc(postId);

    batch.update(contractRef, {
      'status': 'cancelled',
      'cancelRequest.status': 'approved',
      'cancelRequest.resolvedAt': FieldValue.serverTimestamp(),
    });

    batch.update(tenantWallet, {
      'balance': FieldValue.increment(deposit),
    });

    batch.update(postRef, {
      'isRented': false,
      'status': 'Available',
    });

    await batch.commit();
  }

  // ==================================
  // 3. CHỦ TRỌ TỪ CHỐI HỦY → VI PHẠM
  // ==================================
  Future<void> rejectCancellation({
    required String contractId,
    required String ownerReason,
  }) async {
    final contractRef = _db
        .collection('artifacts')
        .doc('default-app-id')
        .collection('contracts')
        .doc(contractId);

    await contractRef.update({
      'status': 'violation_pending',
      'cancelRequest.status': 'rejected',
      'cancelRequest.ownerReason': ownerReason,
      'cancelRequest.rejectedAt': FieldValue.serverTimestamp(),
    });
  }

  // ===================================================
  // 4. NGƯỜI THUÊ CHẤP NHẬN VI PHẠM → MẤT TIỀN CỌC
  // ===================================================
  Future<void> confirmViolation({
    required String contractId,
    required double deposit,
    required String landlordId,
  }) async {
    final batch = _db.batch();

    final contractRef = _db
        .collection('artifacts')
        .doc('default-app-id')
        .collection('contracts')
        .doc(contractId);

    final landlordWallet = _db
        .collection('artifacts')
        .doc('default-app-id')
        .collection('users')
        .doc(landlordId)
        .collection('user_profile')
        .doc('details');

    batch.update(contractRef, {
      'status': 'cancelled',
      'cancelRequest.status': 'confirmed_violation',
      'cancelRequest.resolvedAt': FieldValue.serverTimestamp(),
    });

    batch.update(landlordWallet, {
      'balance': FieldValue.increment(deposit),
    });

    await batch.commit();
  }
}
