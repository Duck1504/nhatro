import 'package:cloud_firestore/cloud_firestore.dart';


class ContractModel {
  final String id;

  // Thông tin cơ bản
  final String tenantName;
  final String location;
  final double rentPrice;
  final double deposit;
  final DateTime signedDate;
  final String pdfPath;

  // Thông tin định danh
  final String? tenantId;
  final String? landlordId;

  // Nội dung PDF (base64)
  final String pdfContentBase64;

  /// Trạng thái hợp đồng:
  /// active | pending_cancellation | cancelled
  final String status;

  /// Yêu cầu hủy hợp đồng (quan trọng cho xử lý vi phạm)
  /// null nếu chưa có yêu cầu
  ///
  /// Cấu trúc:
  /// {
  ///   status: requested | approved | rejected | confirmed_violation
  ///   reason: String
  ///   ownerResponse: String?
  ///   requestedAt: Timestamp
  ///   resolvedAt: Timestamp?
  /// }
  final Map<String, dynamic>? cancelRequest;

  ContractModel({
    required this.id,
    required this.tenantName,
    required this.location,
    required this.rentPrice,
    required this.deposit,
    required this.signedDate,
    required this.pdfPath,
    this.tenantId,
    this.landlordId,
    required this.pdfContentBase64,
    required this.status,
    this.cancelRequest,
  });

  // ===================== FROM FIRESTORE =====================
  factory ContractModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;

    return ContractModel(
      id: doc.id,
      tenantName: data['tenantName'] ?? 'Không rõ',
      location: data['location'] ?? 'Không rõ',
      rentPrice: (data['rentPrice'] ?? 0).toDouble(),
      deposit: (data['deposit'] ?? 0).toDouble(),
      signedDate: (data['signedDate'] as Timestamp).toDate(),
      pdfPath: data['pdfPath'] ?? '',

      tenantId: data['tenantId'],
      landlordId: data['landlordId'],

      pdfContentBase64: data['pdfContentBase64'] ?? '',

      // Mặc định là active nếu server chưa có
      status: data['status'] ?? 'active',

      // Yêu cầu hủy (có thể null)
      cancelRequest: data['cancelRequest'],
    );
  }

  // ===================== TO FIRESTORE =====================
  Map<String, dynamic> toMap() {
    final map = {
      'tenantName': tenantName,
      'location': location,
      'rentPrice': rentPrice,
      'deposit': deposit,
      'signedDate': Timestamp.fromDate(signedDate),
      'pdfPath': pdfPath,

      'tenantId': tenantId,
      'landlordId': landlordId,

      'pdfContentBase64': pdfContentBase64,
      'status': status,

      'createdAt': FieldValue.serverTimestamp(),
    };

    // Chỉ lưu cancelRequest nếu có
    if (cancelRequest != null) {
      map['cancelRequest'] = cancelRequest;
    }

    return map;
  }
}
extension ContractModelExt on ContractModel {
  String? get rejectReason {
    return cancelRequest?['ownerResponse'];
  }

  String? get cancelReason {
    return cancelRequest?['reason'];
  }
}
