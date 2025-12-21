import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart'; // Chỉ cần cho Timestamp

// =========================================================================
// RENTAL MODEL (Mô hình Hợp đồng Thuê)
// =========================================================================
class RentalModel {
  final String id; // Contract ID
  final String postId; // ID của bài đăng nhà đã thuê
  final String postTitle;
  final double monthlyRent;
  final String landlordId;
  final String tenantId; // ID của người thuê (user hiện tại)
  final DateTime startDate;
  final DateTime endDate;
  final String contractUrl; // Link đến hợp đồng (PDF, image,...)

  RentalModel({
    required this.id,
    required this.postId,
    required this.postTitle,
    required this.monthlyRent,
    required this.landlordId,
    required this.tenantId,
    required this.startDate,
    required this.endDate,
    required this.contractUrl,
  });

  // Factory constructor để tạo đối tượng từ DocumentSnapshot của Firestore
  factory RentalModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return RentalModel(
      id: doc.id,
      postId: data['postId'] ?? '',
      postTitle: data['postTitle'] ?? 'Không có tiêu đề',
      monthlyRent: (data['monthlyRent'] as num?)?.toDouble() ?? 0.0,
      landlordId: data['landlordId'] ?? '',
      tenantId: data['tenantId'] ?? '',
      startDate: (data['startDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
      endDate: (data['endDate'] as Timestamp?)?.toDate() ?? DateTime.now().add(const Duration(days: 365)),
      contractUrl: data['contractUrl'] ?? 'Không có URL',
    );
  }
}