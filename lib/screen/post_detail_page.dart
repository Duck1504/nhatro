import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../model/post_model.dart';
import 'package:intl/intl.dart';
import 'package:panorama_viewer/panorama_viewer.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../chat/chat_page.dart';

import '../contract/contract_pdf_entry_page.dart';

class PostDetailPage extends StatefulWidget {
  final PostModel post;
  const PostDetailPage({super.key, required this.post});

  @override
  State<PostDetailPage> createState() => _PostDetailPageState();
}

class _PostDetailPageState extends State<PostDetailPage> {
  int _currentPage = 0;

  String _formatCurrency(double amount) {
    final formatter = NumberFormat('#,##0', 'vi_VN');
    return '${formatter.format(amount)}';
  }

  // Widget hiển thị ô chi phí nhỏ (Grid Item)
  Widget _buildCostItem(IconData icon, String label, double price, String status, {String unit = ''}) {
    bool isFree = status == 'free';
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade100),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 5)],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: Colors.indigo, size: 24),
          const SizedBox(height: 8),
          Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
          const SizedBox(height: 4),
          Text(
            isFree ? 'Free' : '${_formatCurrency(price)}${unit.isNotEmpty ? "/$unit" : ""}',
            style: TextStyle(
              fontSize: 14, 
              fontWeight: FontWeight.bold, 
              color: isFree ? Colors.green : Colors.black87
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 100),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Banner Ảnh & Nút điều hướng
                Stack(
                  children: [
                    SizedBox(
                      height: 350,
                      child: PageView.builder(
                        itemCount: widget.post.imageUrls.length,
                        onPageChanged: (index) => setState(() => _currentPage = index),
                        itemBuilder: (context, index) => Image.network(
                          widget.post.imageUrls[index],
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    // Indicator dots
                    Positioned(
                      bottom: 20,
                      left: 0,
                      right: 0,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(
                          widget.post.imageUrls.length,
                          (index) => Container(
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            width: 8, height: 8,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _currentPage == index ? Colors.white : Colors.white54,
                            ),
                          ),
                        ),
                      ),
                    ),
                    // Nút điều hướng phía trên
                    Positioned(
                      top: 50,
                      left: 16,
                      right: 16,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _buildCircleBtn(Icons.arrow_back, () => Navigator.pop(context)),
                          Row(
                            children: [
                              _buildCircleBtn(Icons.favorite_border, () {}),
                              const SizedBox(width: 12),
                              _buildCircleBtn(Icons.share_outlined, () {}),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 2. Tiêu đề & Giá
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              widget.post.title,
                              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                '${_formatCurrency(widget.post.rentPrice)}',
                                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.red.shade700),
                              ),
                              const Text('/ month', style: TextStyle(color: Colors.grey)),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      const Row(
                        children: [
                          Icon(Icons.location_on, color: Colors.indigo, size: 16),
                          SizedBox(width: 4),
                          Text("Quận Liên Chiểu, Đà Nẵng", style: TextStyle(color: Colors.grey)),
                        ],
                      ),

                      const SizedBox(height: 24),

                      // 3. Virtual Tour Card (Ảnh 360)
                      if (widget.post.image360Url != null && widget.post.image360Url!.isNotEmpty)
                        Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: Colors.grey.shade200),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ClipRRect(
                                borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                                child: SizedBox(
                                  height: 180,
                                  width: double.infinity,
                                  child: PanoramaViewer(
                                    // sensorControl: SensorControl.orientation, // Bật nếu muốn xoay máy
                                    child: Image.network(widget.post.image360Url!, fit: BoxFit.cover),
                                  ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text("Virtual Tour", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                                    const Text("Khám phá không gian phòng trực quan 360° ngay tại đây.", style: TextStyle(color: Colors.grey, fontSize: 13)),
                                    const SizedBox(height: 12),
                                    SizedBox(
                                      width: double.infinity,
                                      child: OutlinedButton.icon(
                                        onPressed: () {},
                                        icon: const Icon(Icons.threesixty),
                                        label: const Text("Chế độ toàn màn hình"),
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: Colors.indigo,
                                          side: const BorderSide(color: Colors.indigo),
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),

                      const SizedBox(height: 24),

                      // 4. Mô tả
                      const Text('Mô tả chi tiết', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      Text(widget.post.description, style: const TextStyle(fontSize: 15, color: Colors.black87, height: 1.5)),

                      const SizedBox(height: 24),

                      // 5. Grid Chi phí & Tiện ích
                      const Text('Chi phí hàng tháng', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 16),
                      GridView.count(
                        crossAxisCount: 2,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        childAspectRatio: 1.5,
                        children: [
                          _buildCostItem(Icons.bolt, 'Tiền điện', widget.post.electricityPrice, 'priced', unit: 'kWh'),
                          _buildCostItem(Icons.water_drop, 'Tiền nước', widget.post.waterPrice, 'priced', unit: 'm³'),
                          _buildCostItem(Icons.directions_car, 'Gửi xe', widget.post.parkingPrice, widget.post.parkingStatus),
                          _buildCostItem(Icons.delete, 'Tiền rác', widget.post.garbagePrice, widget.post.garbageStatus),
                          _buildCostItem(Icons.wifi, 'WiFi', widget.post.wifiPrice, widget.post.wifiStatus),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // 6. Thanh Bottom Bar (Fixed)
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, -5))],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        final currentUser = FirebaseAuth.instance.currentUser!;
                        final chatId = '${widget.post.id}_${currentUser.uid}';

                        final chatRef = FirebaseFirestore.instance.collection('chats').doc(chatId);

                        final doc = await chatRef.get();
                        if (!doc.exists) {
                          await chatRef.set({
                            'postId': widget.post.id,
                            'postTitle': widget.post.title,
                            'ownerId': widget.post.authorId,
                            'renterId': currentUser.uid,
                            'lastMessage': '',
                            'updatedAt': FieldValue.serverTimestamp(),
                          });
                        }

                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ChatPage(
                              chatId: chatId,
                              ownerId: widget.post.authorId,
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.message_outlined),
                      label: const Text("Message"),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.indigo.shade50,
                        foregroundColor: Colors.indigo,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.push(context, MaterialPageRoute(builder: (context) => ContractDataEntryPage(post: widget.post)));
                      },
                      icon: const Icon(Icons.key),
                      label: const Text("Rent Room"),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red.shade600,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCircleBtn(IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
        child: Icon(icon, color: Colors.black87, size: 20),
      ),
    );
  }
}