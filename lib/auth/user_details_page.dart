import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../screen/home_page.dart';

class UserDetailsPage extends StatefulWidget {
  final User user;

  const UserDetailsPage({
    super.key,
    required this.user,
  });

  @override
  State<UserDetailsPage> createState() => _UserDetailsPageState();
}

class _UserDetailsPageState extends State<UserDetailsPage> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  bool _isLoading = false;

  // Màu sắc chủ đạo (Giống Register/Login)
  final Color primaryColor = const Color(0xFF1E88E5);
  final Color secondaryColor = Colors.grey.shade100;

  // Lấy giá trị __app_id từ môi trường (hoặc dùng giá trị mặc định)
  final String canvasAppId = const String.fromEnvironment('APP_ID', defaultValue: 'default-app-id');

  String get _fullPhoneNumber {
    String phone = _phoneController.text.trim().replaceAll(' ', '');
    if (phone.startsWith('0')) {
      phone = phone.substring(1);
    }
    return '+84$phone';
  }

  // Widget cho trường nhập liệu tùy chỉnh
  Widget _buildTextField({
    required TextEditingController controller,
    required String labelText,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    String? prefixText,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: labelText,
        prefixText: prefixText,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        filled: true,
        fillColor: secondaryColor,
        prefixIcon: Icon(icon, color: primaryColor),
      ),
    );
  }

  Future<void> _finalizeRegistration() async {
    // 1. Kiểm tra dữ liệu
    if (_nameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng nhập Họ và Tên.'), backgroundColor: Colors.red),
      );
      return;
    }

    if (_phoneController.text.trim().isEmpty || _phoneController.text.trim().length < 9) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng nhập Số điện thoại hợp lệ.'), backgroundColor: Colors.red),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final user = widget.user;
      final userId = user.uid;

      // 2. CẬP NHẬT TÊN HIỂN THỊ (DisplayName) cho Firebase Auth User
      await user.updateDisplayName(_nameController.text.trim());

      // 3. LƯU THÔNG TIN BỔ SUNG VÀO FIRESTORE
      // Lưu vào: artifacts/{appId}/users/{userId}/user_profile/details
      final userDocRef = _firestore.collection('artifacts').doc(canvasAppId)
          .collection('users').doc(userId)
          .collection('user_profile').doc('details');

      await userDocRef.set({
        'uid': userId,
        'email': user.email,
        'displayName': _nameController.text.trim(),
        'phoneNumber': _fullPhoneNumber,
        'createdAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      // 4. Chuyển thẳng sang trang chính của ứng dụng
      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => const HomePage()),
              (route) => false,
        );
      }

    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi hoàn tất đăng ký: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Hoàn tất Đăng ký', style: TextStyle(color: Colors.black)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(30.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Tiêu đề
              const Text(
                'Bước 2/3: Thông tin cá nhân',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF333333),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Tài khoản Email đã tạo: ${widget.user.email}',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, color: primaryColor),
              ),
              const SizedBox(height: 40),

              // Thẻ (Card) chứa Form
              Card(
                elevation: 10,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(25.0),
                  child: Column(
                    children: [
                      // Trường Họ và Tên
                      _buildTextField(
                        controller: _nameController,
                        labelText: 'Họ và Tên',
                        icon: Icons.person_rounded,
                      ),
                      const SizedBox(height: 20),
                      // Trường Số điện thoại
                      _buildTextField(
                        controller: _phoneController,
                        labelText: 'Số điện thoại',
                        icon: Icons.phone_android,
                        keyboardType: TextInputType.phone,
                        prefixText: '+84 ',
                      ),
                      const SizedBox(height: 30),

                      // Nút Hoàn tất
                      ElevatedButton(
                        onPressed: _isLoading ? null : _finalizeRegistration,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green.shade600, // Màu xanh lá cây nổi bật cho hành động cuối cùng
                          foregroundColor: Colors.white,
                          minimumSize: const Size(double.infinity, 50),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 5,
                        ),
                        child: _isLoading
                            ? const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                            : const Text(
                          'Hoàn tất Đăng ký và vào Trang Chính',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}