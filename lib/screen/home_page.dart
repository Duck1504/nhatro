import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart'; // Import cần thiết
import 'add_post_page.dart'; // Import AddPostPage
import 'profile_page.dart';
import '../model/post_model.dart'; // Import PostModel
import 'post_detail_page.dart'; // Import trang chi tiết
import 'package:intl/intl.dart'; // Để định dạng tiền tệ
import 'contract_page.dart';
import 'contract_list_page.dart';

// Lớp HomePage mới này sẽ là Dashboard chính
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _selectedIndex = 0;

  // Hàm Callback được truyền vào AddPostPage
  // Chức năng: Chuyển về tab Trang chính (index 0) sau khi đăng bài thành công
  void _onPostSuccess() {
    setState(() {
      _selectedIndex = 0; // Chuyển về trang Home (index 0)
    });
  }

  // FIX LỖI: Định nghĩa _pages bằng late final và truyền onPostSuccess vào AddPostPage
  // Điều này đảm bảo _onPostSuccess đã được khởi tạo trước khi được sử dụng.
  late final List<Widget> _pages = [
    const HomeContent(), // Trang chủ thực sự (index 0)
    AddPostPage(onPostSuccess: _onPostSuccess), // Đăng bài (index 1) - ĐÃ TRUYỀN CALLBACK
    const ProfilePage(), // Hồ sơ (index 2)
    const ContractListPage(),
  ];

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ứng dụng Nhà Đất'),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
      ),
      body: _pages[_selectedIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: _onItemTapped,
        selectedItemColor: Colors.green,
        unselectedItemColor: Colors.grey,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home),
            label: 'Trang chính',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.add_box_outlined),
            label: 'Đăng bài',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person),
            label: 'Hồ sơ',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.description),
            label: 'Hợp đồng',
          ),
        ],
      ),
    );
  }
}


class HomeContent extends StatefulWidget {
  const HomeContent({super.key});

  @override
  State<HomeContent> createState() => _HomeContentState();
}

class _HomeContentState extends State<HomeContent> {

  final Stream<QuerySnapshot> _postsStream = FirebaseFirestore.instance
      .collection('posts').where('isRented', isEqualTo: false)
      .orderBy('timestamp', descending: true) // Sắp xếp theo thời gian mới nhất
      .snapshots();

  // Hàm định dạng tiền tệ Việt Nam (VND)
  String _formatCurrency(double amount) {
    final formatter = NumberFormat('#,##0', 'vi_VN');
    return '${formatter.format(amount)} VND';
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: _postsStream,
      builder: (BuildContext context, AsyncSnapshot<QuerySnapshot> snapshot) {
        if (snapshot.hasError) {
          return const Center(child: Text('Đã xảy ra lỗi khi tải dữ liệu.'));
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.data!.docs.isEmpty) {
          return const Center(
            child: Text(
              'Chưa có bài đăng nào. Hãy đăng tin đầu tiên của bạn!',
              style: TextStyle(color: Colors.grey, fontSize: 16),
              textAlign: TextAlign.center,
            ),
          );
        }

        // Chuyển đổi dữ liệu Firestore thành danh sách PostModel
        final List<PostModel> posts = snapshot.data!.docs
            .map((doc) => PostModel.fromFirestore(doc))
            .toList();

        return ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: posts.length,
          itemBuilder: (context, index) {
            final post = posts[index];
            return _buildPostCard(context, post); // Sử dụng PostCard
          },
        );
      },
    );
  }

  // Widget PostCard - Hiển thị ảnh và tiêu đề
  Widget _buildPostCard(BuildContext context, PostModel post) {
    // Lấy URL ảnh đầu tiên, hoặc chuỗi rỗng nếu danh sách trống
    final String thumbnailUrl = post.imageUrls.isNotEmpty ? post.imageUrls[0] : '';

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 5,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
      ),
      child: InkWell(
        onTap: () {
          // Chuyển đến trang chi tiết khi bấm vào thẻ
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) => PostDetailPage(post: post),
            ),
          );
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Hình ảnh
            ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(15)),
              child: Container(
                height: 180,
                width: double.infinity,
                color: Colors.grey.shade300,
                child: thumbnailUrl.isNotEmpty
                    ? Image.network(
                  thumbnailUrl,
                  fit: BoxFit.cover,
                  loadingBuilder: (context, child, loadingProgress) {
                    if (loadingProgress == null) return child;
                    return Center(
                      child: CircularProgressIndicator(
                        value: loadingProgress.expectedTotalBytes != null
                            ? loadingProgress.cumulativeBytesLoaded / loadingProgress.expectedTotalBytes!
                            : null,
                      ),
                    );
                  },
                  errorBuilder: (context, error, stackTrace) => const Center(
                    child: Icon(Icons.broken_image, size: 40, color: Colors.grey),
                  ),
                )
                    : const Center( // Placeholder khi không có URL
                  child: Icon(Icons.image_not_supported, size: 40, color: Colors.grey),
                ),
              ),
            ),

            // 2. Nội dung text
            Padding(
              padding: const EdgeInsets.all(12.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Tiêu đề
                  Text(
                    post.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 5),
                  // Giá thuê
                  Text(
                    _formatCurrency(post.rentPrice),
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: Colors.red.shade600,
                    ),
                  ),
                  const SizedBox(height: 5),
                  // Mô tả tóm tắt (hoặc địa chỉ nếu có)
                  Text(
                    post.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 14, color: Colors.grey.shade700),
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