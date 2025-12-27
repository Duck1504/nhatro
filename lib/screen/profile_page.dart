import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

import '../model/post_model.dart';
import 'post_detail_page.dart';
import '../auth/auth_gate.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  User? get user => FirebaseAuth.instance.currentUser;

  final String canvasAppId =
      const String.fromEnvironment('APP_ID', defaultValue: 'default-app-id');

  String _formatCurrency(double amount) {
    final formatter = NumberFormat('#,##0', 'vi_VN');
    return '${formatter.format(amount)} VND';
  }

  Future<void> _signOut() async {
    try {
      await FirebaseAuth.instance.signOut();
      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const AuthGate()),
          (_) => false,
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lỗi khi đăng xuất: $e')),
      );
    }
  }

  Stream<DocumentSnapshot> _userProfileStream() {
    return _firestore
        .collection('artifacts')
        .doc(canvasAppId)
        .collection('users')
        .doc(user!.uid)
        .collection('user_profile')
        .doc('details')
        .snapshots();
  }

  Future<void> _deletePost(String postId) async {
    final bool? confirm = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Xác nhận xóa'),
        content: const Text('Bạn có chắc chắn muốn xóa bài đăng này không?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Hủy'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Xóa', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await _firestore.collection('posts').doc(postId).delete();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã xóa bài đăng')),
      );
    }
  }

  Widget _buildUserInfo() {
    return StreamBuilder<DocumentSnapshot>(
      stream: _userProfileStream(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(20),
            child: Center(child: CircularProgressIndicator()),
          );
        }

        if (!snapshot.hasData || !snapshot.data!.exists) {
          return const Padding(
            padding: EdgeInsets.all(20),
            child: Text('Chưa có thông tin sinh viên'),
          );
        }

        final data = snapshot.data!.data() as Map<String, dynamic>;

        final displayName = data['displayName'] ?? '---';
        final dob = data['dateOfBirth'] ?? '---';
        final studentId = data['studentId'] ?? '---';
        final schoolYear = data['schoolYear'] ?? '---';
        final email = user?.email ?? '---';
        final double balance = (data['balance'] != null)
            ? (data['balance'] is int
                ? (data['balance'] as int).toDouble()
                : (data['balance'] as num).toDouble())
            : 0.0;

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Thông tin sinh viên',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.indigo,
                ),
              ),
              const Divider(),

              _buildInfoRow(Icons.person, 'Họ tên', displayName),
              _buildInfoRow(Icons.badge, 'MSSV', studentId),
              _buildInfoRow(Icons.cake, 'Ngày sinh', dob),
              _buildInfoRow(Icons.school, 'Niên khóa', schoolYear),
              _buildInfoRow(Icons.email, 'Email', email),

              const SizedBox(height: 16),
              // Số dư ví
              Row(
                children: [
                  Icon(Icons.account_balance_wallet, color: Colors.green.shade700),
                  const SizedBox(width: 10),
                  const Text(
                    'Số dư ví:',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _formatCurrency(balance),
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, color: Colors.green),
                  ),
                  const Spacer(),
                  ElevatedButton(
                    onPressed: () => _showDepositDialog(balance),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green.shade700,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(10, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    child: const Text('Nạp tiền'),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              ElevatedButton.icon(
                onPressed: _signOut,
                icon: const Icon(Icons.logout),
                label: const Text('ĐĂNG XUẤT'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red.shade700,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showDepositDialog(double currentBalance) {
    final _depositController = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Nạp tiền vào ví'),
        content: TextField(
          controller: _depositController,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Số tiền muốn nạp',
            prefixIcon: Icon(Icons.attach_money),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            onPressed: () async {
              final amount = double.tryParse(_depositController.text) ?? 0;
              if (amount <= 0) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Vui lòng nhập số tiền hợp lệ!')),
                );
                return;
              }
              // Cập nhật số dư ví trên Firestore
              final userDoc = _firestore
                  .collection('artifacts')
                  .doc(canvasAppId)
                  .collection('users')
                  .doc(user!.uid)
                  .collection('user_profile')
                  .doc('details');
              await userDoc.set({
                'balance': currentBalance + amount,
              }, SetOptions(merge: true));
              if (mounted) Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Nạp thành công: ${_formatCurrency(amount)}')),
              );
            },
            child: const Text('Xác nhận'),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, size: 20, color: Colors.grey.shade700),
          const SizedBox(width: 10),
          SizedBox(
            width: 90,
            child: Text(
              '$label:',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade700,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUserPostCard(BuildContext context, PostModel post) {
    final thumbnailUrl =
        post.imageUrls.isNotEmpty ? post.imageUrls.first : '';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: thumbnailUrl.isNotEmpty
            ? Image.network(thumbnailUrl, width: 80, fit: BoxFit.cover)
            : const Icon(Icons.image, size: 40),
        title: Text(post.title),
        subtitle: Text(
          _formatCurrency(post.rentPrice),
          style: TextStyle(color: Colors.red.shade600),
        ),
        trailing: IconButton(
          icon: const Icon(Icons.delete, color: Colors.red),
          onPressed: () => _deletePost(post.id),
        ),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => PostDetailPage(post: post),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (user == null) {
      return const Center(child: Text('Vui lòng đăng nhập'));
    }

    final userPostsStream = _firestore
        .collection('posts')
        .where('authorId', isEqualTo: user!.uid)
        .orderBy('timestamp', descending: true)
        .snapshots();

    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildUserInfo(),

            const Padding(
              padding: EdgeInsets.fromLTRB(16, 20, 16, 10),
              child: Text(
                'Bài đăng của tôi',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.indigo,
                ),
              ),
            ),
            const Divider(),

            StreamBuilder<QuerySnapshot>(
              stream: userPostsStream,
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                final posts = snapshot.data!.docs
                    .map((doc) => PostModel.fromFirestore(doc))
                    .toList();

                if (posts.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.all(20),
                    child: Text('Bạn chưa đăng bài nào'),
                  );
                }

                return ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: posts.length,
                  itemBuilder: (context, index) =>
                      _buildUserPostCard(context, posts[index]),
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
