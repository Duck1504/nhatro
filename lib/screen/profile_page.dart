import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../model/post_model.dart';
import 'post_detail_page.dart';
// THÊM IMPORT TRANG ĐĂNG NHẬP/AUTH GATE
// Đảm bảo đường dẫn này đúng với tệp AuthGate của bạn
import '../auth/auth_gate.dart';

// Trang Hồ Sơ (Profile) - Nơi người dùng quản lý tài khoản và bài đăng của mình
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  // Sử dụng FirebaseAuth.instance để lấy User, không cần biến user riêng
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  User? get user => FirebaseAuth.instance.currentUser;

  // Hàm định dạng tiền tệ
  String _formatCurrency(double amount) {
    final formatter = NumberFormat('#,##0', 'vi_VN');
    return '${formatter.format(amount)} VND';
  }

  // HÀM ĐĂNG XUẤT ĐÃ CẬP NHẬT: THÊM ĐIỀU HƯỚNG MẠNH MẼ
  Future<void> _signOut() async {
    try {
      await FirebaseAuth.instance.signOut();

      // Xóa tất cả các màn hình khỏi stack và chuyển đến màn hình AuthGate
      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => const AuthGate()),
              (Route<dynamic> route) => false, // Xóa mọi thứ bên dưới
        );
      }

    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lỗi khi đăng xuất: $e')),
      );
    }
  }

  // Hàm xóa bài đăng khỏi Firestore
  Future<void> _deletePost(String postId) async {
    // Hiển thị hộp thoại xác nhận
    final bool? confirm = await showDialog( // Dùng bool? để xử lý null nếu hộp thoại bị đóng
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Xác nhận xóa'),
        content: const Text('Bạn có chắc chắn muốn xóa bài đăng này không?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Hủy'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Xóa', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await _firestore.collection('posts').doc(postId).delete();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã xóa bài đăng thành công!')),
        );
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi khi xóa bài đăng: $e')),
        );
      }
    }
  }

  // Widget hiển thị bài đăng của người dùng (ĐÃ SỬA LỖI IMAGE URL)
  Widget _buildUserPostCard(BuildContext context, PostModel post) {
    // FIX: Lấy URL ảnh đầu tiên, hoặc chuỗi rỗng nếu danh sách trống
    final String thumbnailUrl = post.imageUrls.isNotEmpty ? post.imageUrls[0] : '';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      child: ListTile(
        contentPadding: const EdgeInsets.all(8),
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Container(
            width: 80,
            height: 80,
            color: Colors.grey.shade200, // Thêm màu nền cho placeholder
            child: thumbnailUrl.isNotEmpty
                ? Image.network(
              thumbnailUrl, // SỬ DỤNG URL ĐÃ SỬA
              width: 80,
              height: 80,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => const Icon(Icons.broken_image, size: 40, color: Colors.grey),
            )
                : const Icon(Icons.image, size: 40, color: Colors.grey), // Placeholder khi không có ảnh
          ),
        ),
        title: Text(
          post.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text(
              _formatCurrency(post.rentPrice),
              style: TextStyle(color: Colors.red.shade600, fontWeight: FontWeight.bold),
            ),
            Text(
              'Đăng: ${DateFormat('dd/MM/yyyy').format(post.timestamp.toDate())}',
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Nút Sửa (Placeholder)
            IconButton(
              icon: const Icon(Icons.edit, color: Colors.blue),
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Chức năng Sửa đang được phát triển.')),
                );
              },
            ),
            // Nút Xóa
            IconButton(
              icon: const Icon(Icons.delete, color: Colors.red),
              onPressed: () => _deletePost(post.id),
            ),
          ],
        ),
        onTap: () {
          // Mở trang chi tiết khi bấm vào bài đăng
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) => PostDetailPage(post: post),
            ),
          );
        },
      ),
    );
  }

  // Widget hiển thị thông tin cá nhân (Họ tên, Email, SĐT)
  Widget _buildUserInfo() {
    // Lấy thông tin từ FirebaseAuth (hoặc từ Firestore nếu bạn đã lưu)
    String displayName = user?.displayName ?? 'Người dùng Nhà Đất (Placeholder)';
    String email = user?.email ?? 'Không có email';
    String phoneNumber = user?.phoneNumber ?? '090xxxxxxx (Placeholder)';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 10.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Thông tin tài khoản',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.indigo),
          ),
          const Divider(),
          _buildInfoRow(Icons.person, 'Họ tên', displayName),
          _buildInfoRow(Icons.email, 'Email', email),
          _buildInfoRow(Icons.phone, 'Số điện thoại', phoneNumber),
          _buildInfoRow(Icons.verified_user, 'UID', user?.uid ?? 'Không xác định'),

          const SizedBox(height: 20),

          // Nút Đăng Xuất
          ElevatedButton.icon(
            onPressed: _signOut,
            icon: const Icon(Icons.logout),
            label: const Text('ĐĂNG XUẤT'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              foregroundColor: Colors.white,
              minimumSize: const Size(double.infinity, 50),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 10),
        ],
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Colors.grey.shade700, size: 20),
          const SizedBox(width: 10),
          SizedBox(
            width: 90,
            child: Text('$label:', style: TextStyle(fontWeight: FontWeight.w600, color: Colors.grey.shade700)),
          ),
          Expanded(
            child: Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (user == null) {
      // Xử lý trường hợp chưa đăng nhập
      return const Center(child: Text('Vui lòng đăng nhập để xem Hồ sơ.'));
    }

    // Stream chỉ lấy các bài đăng mà người dùng hiện tại đã đăng
    final Stream<QuerySnapshot> userPostsStream = _firestore
        .collection('posts')
        .where('authorId', isEqualTo: user!.uid)
        .orderBy('timestamp', descending: true)
        .snapshots();

    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Phần Thông tin Cá nhân và Nút Đăng xuất
            _buildUserInfo(),

            const Padding(
              padding: EdgeInsets.fromLTRB(16, 20, 16, 10),
              child: Text(
                'Bài đăng của tôi',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.indigo),
              ),
            ),
            const Divider(indent: 16, endIndent: 16),

            // 2. Danh sách Bài đăng đã tạo
            StreamBuilder<QuerySnapshot>(
              stream: userPostsStream,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(child: Text('Lỗi tải bài đăng.'));
                }
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.data!.docs.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.all(20.0),
                    child: Center(
                      child: Text('Bạn chưa đăng bài viết nào.', style: TextStyle(color: Colors.grey)),
                    ),
                  );
                }

                final List<PostModel> posts = snapshot.data!.docs
                    .map((doc) => PostModel.fromFirestore(doc))
                    .toList();

                return ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: posts.length,
                  itemBuilder: (context, index) {
                    final post = posts[index];
                    return _buildUserPostCard(context, post);
                  },
                );
              },
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}