import 'package:cloud_firestore/cloud_firestore.dart';

class ContractModel {
  final String id;
  final String tenantName;
  final String location;
  final double rentPrice;
  final DateTime signedDate;
  final String pdfPath; // Lưu trữ đường dẫn cũ (tạm thời để không thay đổi cấu trúc)

  // CÁC TRƯỜNG MỚI ĐÃ THÊM:
  final String? tenantId;
  final String? landlordId;
  final String pdfContentBase64; // Nội dung PDF dưới dạng chuỗi Base64

  ContractModel({
    required this.id,
    required this.tenantName,
    required this.location,
    required this.rentPrice,
    required this.signedDate,
    required this.pdfPath,
    this.tenantId, // Thêm vào constructor
    this.landlordId, // Thêm vào constructor
    required this.pdfContentBase64, // Thêm vào constructor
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
      pdfContentBase64: data['pdfContentBase64'] ?? '', // Xử lý trường mới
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

      'createdAt': FieldValue.serverTimestamp(),
    };
  }
}