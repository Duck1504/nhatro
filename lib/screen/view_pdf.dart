import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:pdfx/pdfx.dart'; // Đảm bảo đã thêm package này

// Đổi tên class thành ViewPdfPage
class ViewPdfPage extends StatefulWidget {
  final String pdfBase64;
  final String contractId;

  const ViewPdfPage({
    super.key,
    required this.pdfBase64,
    required this.contractId,
  });

  @override
  // Đổi tên state class
  State<ViewPdfPage> createState() => _ViewPdfPageState();
}

// Đổi tên state class
class _ViewPdfPageState extends State<ViewPdfPage> {
  PdfController? _pdfController;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadPdfController();
  }

  void _loadPdfController() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final Uint8List pdfBytes = base64Decode(widget.pdfBase64);

      _pdfController = PdfController(
        document: PdfDocument.openData(pdfBytes), // KHÔNG await
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Lỗi tải và giải mã PDF: $e';
        });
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
        title: const Text('Xem Hợp đồng'),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Text(
            'Không thể hiển thị hợp đồng:\n$_error',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.red, fontSize: 16),
          ),
        ),
      )
          : PdfView(
        controller: _pdfController!,
      ),
    );
  }
}