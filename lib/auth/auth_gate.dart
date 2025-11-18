import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../screen/home_page.dart';
import 'login_page.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      // Lắng nghe trạng thái đăng nhập của Firebase
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        // Trạng thái Đang kiểm tra (Loading State)
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Scaffold(
            backgroundColor: Colors.white, // Nền trắng sáng
            body: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Icon/Logo thương hiệu
                  const Icon(
                    Icons.home_work_rounded,
                    size: 90,
                    color: Color(0xFF1E88E5), // Màu xanh dương đậm (primary color)
                  ),
                  const SizedBox(height: 20),
                  // Vòng quay loading được style lại
                  const SizedBox(
                    width: 40,
                    height: 40,
                    child: CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF1E88E5)),
                      strokeWidth: 4,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Đang xác thực...',
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.grey.shade600,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        // User ĐÃ đăng nhập thành công
        if (snapshot.hasData && snapshot.data != null) {
          // Chuyển thẳng đến trang chính (HomePage - Dashboard)
          return const HomePage();
        }

        // User CHƯA đăng nhập
        return const LoginPage();
      },
    );
  }
}