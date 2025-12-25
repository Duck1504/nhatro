import 'package:cloud_firestore/cloud_firestore.dart';

class ContractModel {
  final String id;
  final String tenantName;
  final String location;
  final double rentPrice;
  final DateTime signedDate;
  final String pdfPath;

  // CÁC TRƯỜNG MỚI ĐÃ THÊM:
  final String? tenantId;
  final String? landlordId;
  final String pdfContentBase64;
  
  // TRƯỜNG TRẠNG THÁI MỚI: 
  // 'active' (đang hiệu lực), 'pending_cancellation' (chờ chủ nhà duyệt), 'cancelled' (đã hủy)
  final String status; 

  ContractModel({
    required this.id,
    required this.tenantName,
    required this.location,
    required this.rentPrice,
    required this.signedDate,
    required this.pdfPath,
    this.tenantId,
    this.landlordId,
    required this.pdfContentBase64,
    required this.status, // Thêm vào constructor
  });

  // Chuyển từ DocumentSnapshot của Firestore sang ContractModel
  factory ContractModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return ContractModel(
      id: doc.id,
      tenantName: data['tenantName'] ?? 'Không rõ',
      location: data['location'] ?? 'Không rõ',
      rentPrice: (data['rentPrice'] ?? 0).toDouble(),
      signedDate: (data['signedDate'] as Timestamp).toDate(),
      pdfPath: data['pdfPath'] ?? '',

      // ĐỌC CÁC TRƯỜNG MỚI:
      tenantId: data['tenantId'],
      landlordId: data['landlordId'],
      pdfContentBase64: data['pdfContentBase64'] ?? '',
      
      // Đọc trạng thái, mặc định là 'active' nếu trên server chưa có
      status: data['status'] ?? 'active', 
    );
  }

  // Chuyển ContractModel sang Map để lưu vào Firestore
  Map<String, dynamic> toMap() {
    return {
      'tenantName': tenantName,
      'location': location,
      'rentPrice': rentPrice,
      'signedDate': Timestamp.fromDate(signedDate),
      'pdfPath': pdfPath,

      // LƯU CÁC TRƯỜNG MỚI:
      'tenantId': tenantId,
      'landlordId': landlordId,
      'pdfContentBase64': pdfContentBase64,
      'status': status, // Lưu trạng thái

      'createdAt': FieldValue.serverTimestamp(),
    };
  }
}