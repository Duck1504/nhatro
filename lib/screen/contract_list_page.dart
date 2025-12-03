import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../model/contract_model.dart';
import 'view_pdf.dart'; // Import màn hình xem chi tiết PDF

class ContractListPage extends StatelessWidget {
  const ContractListPage({super.key});

  @override
  Widget build(BuildContext context) {
    final currentUser = FirebaseAuth.instance.currentUser;

    if (currentUser == null) {
      return const Center(
        child: Text(
          "Vui lòng đăng nhập để xem danh sách hợp đồng.",
          style: TextStyle(fontSize: 16, color: Colors.grey),
          textAlign: TextAlign.center,
        ),
      );
    }

    final currentUserId = currentUser.uid;
    const appId = 'default-app-id'; // Phải khớp với _appId trong generator

    return Scaffold(
      appBar: AppBar(
        title: const Text('Danh sách Hợp đồng'),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<QuerySnapshot>(
        // Truy vấn tất cả hợp đồng mà người dùng hiện tại là người thuê HOẶC người cho thuê
        stream: FirebaseFirestore.instance
            .collection('artifacts')
            .doc(appId)
            .collection('contracts')
            .where(
          Filter.or(
            Filter('tenantId', isEqualTo: currentUserId),
            Filter('landlordId', isEqualTo: currentUserId),
          ),
        )
            //.orderBy('signedDate', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('Lỗi tải dữ liệu: ${snapshot.error}'));
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          // CHỈNH SỬA TẠI ĐÂY: Dùng ContractModel.fromFirestore(doc)
          final contracts = snapshot.data!.docs.map((doc) {
            // Sử dụng factory method để tạo model từ DocumentSnapshot
            return ContractModel.fromFirestore(doc);
          }).toList();

          if (contracts.isEmpty) {
            return const Center(
              child: Text(
                "Bạn chưa có hợp đồng thuê hoặc cho thuê nào.",
                style: TextStyle(color: Colors.grey, fontSize: 16),
                textAlign: TextAlign.center,
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(8.0),
            itemCount: contracts.length,
            itemBuilder: (context, index) {
              final contract = contracts[index];
              final isLandlord = contract.landlordId == currentUserId;

              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                elevation: 3,
                child: ListTile(
                  leading: const Icon(Icons.description, color: Colors.blueAccent),
                  title: Text(
                    '${contract.tenantName} - ${contract.location}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  // Lưu ý: Tôi giả định signedDate là kiểu DateTime, nên sử dụng .day/.month/.year
                  subtitle: Text(
                    isLandlord
                        ? 'Vai trò: Chủ nhà (Đã ký: ${contract.signedDate.day}/${contract.signedDate.month}/${contract.signedDate.year})'
                        : 'Vai trò: Người thuê (Đã ký: ${contract.signedDate.day}/${contract.signedDate.month}/${contract.signedDate.year})',
                  ),
                  onTap: () {
                    // Chuyển đến màn hình xem chi tiết PDF
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) => ViewPdfPage(
                          pdfBase64: contract.pdfContentBase64,
                          contractId: contract.id,
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}