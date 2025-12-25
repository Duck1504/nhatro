import 'package:firebase_auth/firebase_auth.dart'; // Thêm import này
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'add_post_page.dart'; 
import 'profile_page.dart';
import '../model/post_model.dart'; 
import 'post_detail_page.dart'; 
import 'package:intl/intl.dart'; 
import 'contract_list_page.dart';
import '../chat/chat_list_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _selectedIndex = 0;
  // Email tài khoản chủ duy nhất
  final String adminEmail = 'hutech2025@gmail.com';

  void _onPostSuccess() {
    setState(() {
      _selectedIndex = 0; 
    });
  }

  @override
  Widget build(BuildContext context) {
    // Lấy thông tin user hiện tại
    final user = FirebaseAuth.instance.currentUser;
    final bool isLandlord = user?.email == adminEmail;

    // Thiết lập danh sách các trang dựa trên quyền
    // Nếu là admin: [Trang chính, Đăng bài, Hồ sơ, Hợp đồng]
    // Nếu là khách: [Trang chính, Hồ sơ, Hợp đồng]
    final List<Widget> pages = [
      const HomeContent(),
      if (isLandlord) AddPostPage(onPostSuccess: _onPostSuccess),
      const ProfilePage(),
      const ContractListPage(),
      const ChatListPage(),
    ];

    return Scaffold(
      body: pages[_selectedIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (index) => setState(() => _selectedIndex = index),
        selectedItemColor: Colors.green.shade700,
        unselectedItemColor: Colors.grey,
        type: BottomNavigationBarType.fixed,
        items: [
          const BottomNavigationBarItem(icon: Icon(Icons.home_filled), label: 'Trang chính'),
          // CHỈ HIỂN THỊ NÚT ĐĂNG BÀI NẾU LÀ TÀI KHOẢN CHỦ
          if (isLandlord)
            const BottomNavigationBarItem(icon: Icon(Icons.add_box), label: 'Đăng bài'),
          
          const BottomNavigationBarItem(icon: Icon(Icons.person), label: 'Hồ sơ'),
          const BottomNavigationBarItem(icon: Icon(Icons.description), label: 'Hợp đồng'),
          const BottomNavigationBarItem(icon: Icon(Icons.message), label: 'Tin nhắn'),
        ],
      ),
    );
  }
}

// --- GIỮ NGUYÊN PHẦN HomeContent PHÍA DƯỚI ---
class HomeContent extends StatelessWidget {
  const HomeContent({super.key});

  String _formatCurrency(double amount) {
    final formatter = NumberFormat('#,##0', 'vi_VN');
    return '${formatter.format(amount)} VND';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 15, 20, 10),
              child: Text(
                'Khám phá phòng tốt',
                style: TextStyle(
                  fontSize: 26, 
                  fontWeight: FontWeight.bold, 
                  color: Colors.black,
                  letterSpacing: -0.5,
                ),
              ),
            ),
            Expanded(
              child: StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('posts')
                    .where('isRented', isEqualTo: false)
                    .orderBy('timestamp', descending: true)
                    .snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.hasError) return const Center(child: Text('Lỗi tải dữ liệu'));
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                    return const Center(child: Text('Chưa có bài đăng nào.'));
                  }

                  final List<PostModel> posts = snapshot.data!.docs
                      .map((doc) => PostModel.fromFirestore(doc))
                      .toList();

                  return ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    itemCount: posts.length,
                    itemBuilder: (context, index) => _buildPostCard(context, posts[index]),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPostCard(BuildContext context, PostModel post) {
    final String thumbnailUrl = post.imageUrls.isNotEmpty ? post.imageUrls[0] : '';

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06), 
            blurRadius: 15, 
            offset: const Offset(0, 5)
          )
        ],
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => Navigator.push(
          context, 
          MaterialPageRoute(builder: (context) => PostDetailPage(post: post))
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                  child: thumbnailUrl.isNotEmpty 
                    ? Image.network(thumbnailUrl, height: 210, width: double.infinity, fit: BoxFit.cover)
                    : Container(height: 210, color: Colors.grey.shade200, child: const Icon(Icons.image)),
                ),
                if (post.image360Url != null && post.image360Url!.isNotEmpty)
                  Positioned(
                    top: 12, right: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.6), 
                        borderRadius: BorderRadius.circular(10)
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.threesixty, color: Colors.white, size: 16),
                          SizedBox(width: 4),
                          Text("360°", style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          post.title, 
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold), 
                          maxLines: 1, 
                          overflow: TextOverflow.ellipsis
                        )
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _formatCurrency(post.rentPrice), 
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Colors.red.shade700)
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    post.description, 
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 14), 
                    maxLines: 2, 
                    overflow: TextOverflow.ellipsis
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}