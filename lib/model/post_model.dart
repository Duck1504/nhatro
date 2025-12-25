import 'package:cloud_firestore/cloud_firestore.dart';

class PostModel {
  final String id;
  final String title;
  final String description;
  final List<String> imageUrls;
  final String authorId;
  final String location; // <--- THÊM location để điền vào Hợp đồng
  final double rentPrice;
  final double electricityPrice;
  final double waterPrice;
  final String parkingStatus;
  final double parkingPrice;
  final String garbageStatus;
  final double garbagePrice;
  final String wifiStatus;
  final double wifiPrice;
  final Timestamp timestamp;
  final String? image360Url;
  PostModel({
    required this.id,
    required this.title,
    required this.description,
    required this.imageUrls,
    required this.authorId,
    required this.location, // <--- BẮT BUỘC
    required this.rentPrice,
    required this.electricityPrice,
    required this.waterPrice,
    required this.parkingStatus,
    required this.parkingPrice,
    required this.garbageStatus,
    required this.garbagePrice,
    required this.wifiStatus,
    required this.wifiPrice,
    required this.timestamp,
    this.image360Url,
  });

  // Factory constructor để tạo PostModel từ DocumentSnapshot của Firestore
  factory PostModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;

    final List<String> fetchedImageUrls = (data['imageUrls'] as List<dynamic>?)
        ?.map((item) => item.toString())
        .toList() ?? [];

    return PostModel(
      id: doc.id,
      title: data['title'] ?? 'Không có tiêu đề',
      description: data['description'] ?? 'Không có mô tả',
      imageUrls: fetchedImageUrls,
      authorId: data['authorId'] ?? '',
      location: data['location'] ?? 'Chưa xác định', // Giả định có trường location
      rentPrice: (data['rentPrice'] ?? 0.0).toDouble(),
      electricityPrice: (data['electricityPrice'] ?? 0.0).toDouble(),
      waterPrice: (data['waterPrice'] ?? 0.0).toDouble(),
      parkingStatus: data['parkingStatus'] ?? 'priced',
      parkingPrice: (data['parkingPrice'] ?? 0.0).toDouble(),
      garbageStatus: data['garbageStatus'] ?? 'priced',
      garbagePrice: (data['garbagePrice'] ?? 0.0).toDouble(),
      wifiStatus: data['wifiStatus'] ?? 'priced',
      wifiPrice: (data['wifiPrice'] ?? 0.0).toDouble(),
      timestamp: data['timestamp'] ?? Timestamp.now(),
      image360Url: data['image360Url'],
    );
  }
}