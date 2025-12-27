import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:http/http.dart' as http;
import '../screen/home_page.dart';

/// Cloudinary config
const String CLOUDINARY_CLOUD_NAME = 'dduckur5o';
const String CLOUDINARY_UPLOAD_PRESET = 'nhatro_upload';

class UserDetailsPage extends StatefulWidget {
  final User user;

  const UserDetailsPage({super.key, required this.user});

  @override
  State<UserDetailsPage> createState() => _UserDetailsPageState();
}

class _UserDetailsPageState extends State<UserDetailsPage> {
  final _nameController = TextEditingController();
  final _dobController = TextEditingController();
  final _studentIdController = TextEditingController();
  final _schoolYearController = TextEditingController();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final ImagePicker _picker = ImagePicker();

  bool _isLoading = false;

  final String canvasAppId =
      const String.fromEnvironment('APP_ID', defaultValue: 'default-app-id');

  /// =========================
  /// CHỤP ẢNH + OCR
  /// =========================
  Future<void> _scanStudentCard() async {
  final XFile? photo =
      await _picker.pickImage(source: ImageSource.camera);

  if (photo == null) return;

  await _handleStudentCardImage(photo);
}
// chup anh the sinh vien tu thu vien anh
Future<void> _pickStudentCardFromGallery() async {
  final XFile? image =
      await _picker.pickImage(source: ImageSource.gallery);

  if (image == null) return;

  await _handleStudentCardImage(image);
}

  Future<void> _handleStudentCardImage(XFile image) async {
  await _performOCR(image.path);
}

  /// OCR TEXT
  Future<void> _performOCR(String imagePath) async {
    final inputImage = InputImage.fromFilePath(imagePath);
    final textRecognizer =
        TextRecognizer(script: TextRecognitionScript.latin);

    final RecognizedText recognizedText =
        await textRecognizer.processImage(inputImage);

    final text = recognizedText.text;

    /// Regex tách dữ liệu (có thể chỉnh tùy thẻ trường)
    final nameMatch =
        RegExp(r'Họ tên[:\s]*([^\n]+)', caseSensitive: false).firstMatch(text);
    final dobMatch =
        RegExp(r'Ngày sinh[:\s]*([0-9/]+)', caseSensitive: false)
            .firstMatch(text);
    final idMatch =
        RegExp(r'MSSV[:\s]*([A-Za-z0-9]+)', caseSensitive: false)
            .firstMatch(text);
    final yearMatch =
        RegExp(r'khóa[:\s]*(19|20)\d{2}\s*-\s*(19|20)\d{2}', caseSensitive: false)
            .firstMatch(text);

    setState(() {
      if (nameMatch != null) _nameController.text = nameMatch.group(1)!;
      if (dobMatch != null) _dobController.text = dobMatch.group(1)!;
      if (idMatch != null) _studentIdController.text = idMatch.group(1)!;
      if (yearMatch != null) _schoolYearController.text = yearMatch.group(0)!.replaceAll(
        RegExp(r'khóa[:\s]*', caseSensitive: false), '').replaceAll(' ', '');
    });

    textRecognizer.close();
  }
  /// =========================
  /// LƯU FIRESTORE
  /// =========================
  Future<void> _finalizeRegistration() async {
    if (_nameController.text.isEmpty ||
        _studentIdController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Vui lòng quét thẻ sinh viên hợp lệ'),
            backgroundColor: Colors.red),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final user = widget.user;

      await user.updateDisplayName(_nameController.text);

      final docRef = _firestore
          .collection('artifacts')
          .doc(canvasAppId)
          .collection('users')
          .doc(user.uid)
          .collection('user_profile')
          .doc('details');

      await docRef.set({
        'uid': user.uid,
        'email': user.email,
        'displayName': _nameController.text,
        'dateOfBirth': _dobController.text,
        'studentId': _studentIdController.text,
        'schoolYear': _schoolYearController.text,
        'createdAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const HomePage()),
          (_) => false,
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lỗi: $e'), backgroundColor: Colors.red),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  /// =========================
  /// UI
  /// =========================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Xác thực Sinh viên')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Row(
  children: [
    Expanded(
      child: ElevatedButton.icon(
        onPressed: _scanStudentCard,
        icon: const Icon(Icons.document_scanner),
        label: const Text('Chụp thẻ'),
      ),
    ),
    const SizedBox(width: 12),
    Expanded(
      child: ElevatedButton.icon(
        onPressed: _pickStudentCardFromGallery,
        icon: const Icon(Icons.photo_library),
        label: const Text('Chọn ảnh'),
      ),
    ),
  ],
),
const SizedBox(height: 20),

            const SizedBox(height: 20),
            _buildField('Họ và tên', _nameController),
            _buildField('Ngày sinh', _dobController),
            _buildField('MSSV', _studentIdController),
            _buildField('Niên khóa', _schoolYearController),

            const SizedBox(height: 30),
            ElevatedButton(
              onPressed: _isLoading ? null : _finalizeRegistration,
              child: _isLoading
                  ? const CircularProgressIndicator(color: Colors.white)
                  : const Text('Hoàn tất'),
            )
          ],
        ),
      ),
    );
  }

  Widget _buildField(String label, TextEditingController controller) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: TextField(
        controller: controller,
        decoration: InputDecoration(
          labelText: label,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }
}
