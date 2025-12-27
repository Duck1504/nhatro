import 'dart:io';
import 'dart:typed_data';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import '../model/post_model.dart';
import '../model/contract_model.dart';

class ContractPdfGenerator {
  final PostModel post;
  final Map<String, dynamic> tenantData;
  final Uint8List? signatureBytes;

  ContractPdfGenerator({
    required this.post,
    required this.tenantData,
    required this.signatureBytes,
  });


  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final String _appId = 'default-app-id'; // CẦN ĐẢM BẢO GIÁ TRỊ NÀY KHỚP VỚI CÁC CHỖ KHÁC
  final String _landlordName = "Đại học hutech";
  final String _landlordPhone = "02822483333 ";
  final String _landlordCmnd = "123456789";
  final String _landlordIssueDate = "01/01/2020";
  final String _landlordIssuePlace = "Trường đại học công nghệ thành phố Hồ Chí Minh";

  // Hàm định dạng tiền tệ
  String _formatCurrency(double amount) {
    final formatter = NumberFormat('#,##0', 'vi_VN');
    return formatter.format(amount);
  }

  // Hàm xử lý trạng thái chi phí cho Hợp đồng (chi tiết hơn)
  String _getCostDetail(String status, double price, String unit) {
    final statusLower = status.toLowerCase();
    if (statusLower == 'free') {
      return 'Miễn phí.';
    }
    if (statusLower == 'included') {
      return 'Đã bao gồm trong tiền thuê.';
    }
    return '${_formatCurrency(price)} $unit.';
  }

  // HÀM SỬA: Lưu thông tin hợp đồng VÀ nội dung PDF (Base64) vào Firestore
  Future<void> _saveContractMetadata(String pdfBase64Content) async {
    // ID người đang đăng nhập (Là người thuê)
    final userId = _auth.currentUser?.uid;
    // ID của người đăng bài (Là người cho thuê)
    final landlordId = post.authorId;

    if (userId == null) {
      print("Warning: User not logged in. Contract metadata not saved to Firestore.");
      return;
    }

    final today = DateTime.now();

    // Lấy deposit từ tenantData (mặc định 0 nếu không có)
    final double deposit = (tenantData['deposit'] ?? 0).toDouble();

    // Khởi tạo ContractModel với đầy đủ IDs và nội dung Base64
    final contract = ContractModel(
      id: '',
      tenantName: tenantData['name'],
      location: post.location,
      rentPrice: post.rentPrice,
      deposit: deposit,
      signedDate: today,
      pdfPath: '',
      tenantId: userId, // ID Người thuê
      landlordId: landlordId, // ID Người cho thuê
      pdfContentBase64: pdfBase64Content, // Nội dung Base64
      status: 'active'
    );

    try {
      final Map<String, dynamic> contractMap = contract.toMap();

      // LƯU VÀO SUB-COLLECTION 'contracts'
      final docRef = await _db.collection('artifacts').doc(_appId).collection('contracts').add(contractMap);
      print("Contract metadata and content saved successfully with ID: ${docRef.id}");

      // CẬP NHẬT TRẠNG THÁI BÀI ĐĂNG (ẨN BÀI ĐĂNG)
      await _db.collection('posts').doc(post.id).update({'isRented': true});
      print("Post status updated to isRented: true.");

    } catch (e) {
      print("Error saving contract metadata or updating post status to Firestore: $e");
    }
  }

  // Hàm chính tạo PDF
  Future<String> generate() async {
    final pdf = pw.Document();

    // 1. Load Font và tính toán dữ liệu
    final fontData = await rootBundle.load("assets/fonts/SVN-Arial Regular.ttf");
    final ttf = pw.Font.ttf(fontData);

    final today = DateTime.now();
    final day = today.day;
    final month = today.month;
    final year = today.year;

    final double deposit = tenantData['deposit'];
    final int duration = int.tryParse(tenantData['duration'].toString()) ?? 12;
    final int numVehicles = tenantData['numVehicles'] ?? 0;

    final double parkingCostTotal = post.parkingStatus.toLowerCase() == 'priced' ? (post.parkingPrice * numVehicles) : 0.0;
    final double garbageCost = post.garbageStatus.toLowerCase() == 'priced' ? post.garbagePrice : 0.0;
    final double wifiCost = post.wifiStatus.toLowerCase() == 'priced' ? post.wifiPrice : 0.0;
    final double totalFixedServiceFee = parkingCostTotal + garbageCost + wifiCost;

    final endDate = DateTime(today.year, today.month + duration, today.day);
    final endDateFormatted = DateFormat('dd/MM/yyyy').format(endDate);

    // Nội dung PDF (Trang 1)
    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Center(
                child: pw.Text("CỘNG HÒA XÃ HỘI CHỦ NGHĨA VIỆT NAM", style: pw.TextStyle(font: ttf, fontSize: 13, fontWeight: pw.FontWeight.bold)),
              ),
              pw.Center(
                child: pw.Text("Độc lập – Tự do – Hạnh phúc", style: pw.TextStyle(font: ttf, fontSize: 13)),
              ),
              pw.SizedBox(height: 15),
              pw.Center(
                child: pw.Text("HỢP ĐỒNG THUÊ PHÒNG TRỌ", style: pw.TextStyle(font: ttf, fontSize: 16, fontWeight: pw.FontWeight.bold)),
              ),
              pw.SizedBox(height: 20),

              // Ngày ký
              _buildTextRow(ttf, "Hôm nay, ngày $day tháng $month năm $year, tại địa chỉ: ${post.location}.", 10),
              pw.SizedBox(height: 10),

              _buildSectionTitle(ttf, "Chúng tôi gồm:"),
              pw.SizedBox(height: 10),

              // THÔNG TIN BÊN A (CHỦ NHÀ)
              _buildSectionTitle(ttf, "1. Đại diện bên cho thuê phòng trọ (Bên A):", isBold: true),
              _buildFillableRow(ttf, "Ông/bà:", _landlordName),
              _buildFillableRow(ttf, "CMND số:", _landlordCmnd, isBlock: true),
              _buildFillableRow(ttf, "Ngày cấp:", _landlordIssueDate, isBlock: true),
              _buildFillableRow(ttf, "Nơi cấp:", _landlordIssuePlace, isBlock: true),
              _buildFillableRow(ttf, "Số điện thoại:", _landlordPhone),

              pw.SizedBox(height: 15),

              // THÔNG TIN BÊN B (NGƯỜI THUÊ)
              _buildSectionTitle(ttf, "2. Bên thuê phòng trọ (Bên B):", isBold: true),
              _buildFillableRow(ttf, "Ông/bà:", tenantData['name']),
              _buildFillableRow(ttf, "Sinh ngày:", tenantData['dob']),
              _buildFillableRow(ttf, "Nơi đăng ký HK:", tenantData['hk']),
              _buildFillableRow(ttf, "CMND số:", tenantData['cmnd'], isBlock: true),
              _buildFillableRow(ttf, "Ngày cấp:", tenantData['issueDate'], isBlock: true),
              _buildFillableRow(ttf, "Nơi cấp:", tenantData['issuePlace'], isBlock: true),
              _buildFillableRow(ttf, "Số điện thoại:", tenantData['phone']),

              pw.SizedBox(height: 20),
              _buildSectionTitle(ttf, "Điều 1: Mục đích và thời hạn thuê", isUnderline: true),
              _buildTextRow(ttf, "Bên A đồng ý cho Bên B thuê căn phòng tại địa chỉ: ${post.location}.", 10),
              _buildTextRow(ttf, "Thời hạn thuê là: $duration tháng, kể từ ngày ${DateFormat('dd/MM/yyyy').format(today)} đến ngày $endDateFormatted.", 10),

              pw.SizedBox(height: 15),
              _buildSectionTitle(ttf, "Điều 2: Giá thuê, Chi phí và Thanh toán", isUnderline: true),

              _buildTextRow(ttf, "1. Giá thuê:", 10),
              _buildSubItem(ttf, "Giá thuê hàng tháng:", "${_formatCurrency(post.rentPrice)} VNĐ/tháng."),

              pw.SizedBox(height: 5),
              _buildTextRow(ttf, "2. Chi phí dịch vụ và tiện ích hàng tháng:", 10),

              // Chi phí cố định
              _buildSubItem(ttf, "Tiền điện:", "${_formatCurrency(post.electricityPrice)} VNĐ/kWh (theo chỉ số công tơ)."),
              _buildSubItem(ttf, "Tiền nước:", "${_formatCurrency(post.waterPrice)} VNĐ/khối."),
              _buildSubItem(ttf, "Phí Rác:", _getCostDetail(post.garbageStatus, post.garbagePrice, 'VNĐ/tháng')),
              _buildSubItem(ttf, "Phí WiFi:", _getCostDetail(post.wifiStatus, post.wifiPrice, 'VNĐ/tháng')),

              // Chi phí giữ xe
              _buildTextRow(ttf, "Phí Giữ Xe:", 10, paddingLeft: 20),
              _buildTextRow(ttf, " - Số lượng xe đã đăng ký: $numVehicles xe.", 10, paddingLeft: 30),
              if (post.parkingStatus.toLowerCase() == 'priced')
                _buildTextRow(ttf, " - Giá mỗi xe: ${_formatCurrency(post.parkingPrice)} VNĐ/xe/tháng.", 10, paddingLeft: 30),
              _buildTextRow(ttf, " - Tổng phí giữ xe hàng tháng: ${_formatCurrency(parkingCostTotal)} VNĐ.", 10, paddingLeft: 30),

              pw.SizedBox(height: 5),
              pw.Text("Tổng phí dịch vụ cố định hàng tháng (tạm tính): ${_formatCurrency(totalFixedServiceFee)} VNĐ.",
                  style: pw.TextStyle(font: ttf, fontSize: 10, fontWeight: pw.FontWeight.bold)
              ),

              pw.SizedBox(height: 10),
              _buildTextRow(ttf, "3. Tiền đặt cọc:", 10),
              _buildTextRow(ttf, "Bên B đặt cọc: ${_formatCurrency(deposit)} VNĐ. Khoản cọc này sẽ được hoàn lại khi hết hạn hợp đồng nếu không có thiệt hại.", 10, paddingLeft: 10),

              _buildTextRow(ttf, "4. Hình thức thanh toán:", 10),
              _buildTextRow(ttf, "Thanh toán bằng tiền mặt hoặc chuyển khoản vào đầu mỗi tháng. Tiền điện nước và các chi phí phát sinh khác thanh toán vào cuối mỗi tháng.", 10, paddingLeft: 10),

              pw.SizedBox(height: 15),
              _buildSectionTitle(ttf, "Điều 3: Trách nhiệm chung", isUnderline: true),
              _buildTextRow(ttf, " - Hai bên tạo điều kiện cho nhau thực hiện hợp đồng. Bên B có trách nhiệm bảo quản tài sản thuê và tuân thủ các quy định của Bên A.", 10),
              _buildTextRow(ttf, " - Bên nào vi phạm điều khoản chung thì phải chịu trách nhiệm trước pháp luật.", 10),
              _buildTextRow(ttf, " - Hợp đồng được lập thành 02 (hai) bản có giá trị pháp lý như nhau, mỗi bên giữ 01 (một) bản.", 10),

              // Thêm Flexible hoặc Spacer để cố gắng đẩy phần còn lại xuống trang mới nếu cần
              pw.Spacer(),

              // CHỮ KÝ (SẼ BỊ CẮT NẾU TRANG BỊ ĐẦY)
              // Tốt nhất là dùng pw.NewPage() (Xem bên dưới)
            ],
          );
        },
      ),
    );

    // 2. THÊM TRANG THỨ HAI CHỈ CHỨA CHỮ KÝ (Để đảm bảo chữ ký không bị cắt)
    pdf.addPage(

        pw.Page(
            pageFormat: PdfPageFormat.a4,
            build: (pw.Context context) {
              return pw.Column(
                  children: [
                    pw.Align(
      alignment: pw.Alignment.centerRight,
      child: pw.Container(
        width: PdfPageFormat.a4.availableWidth * 0.9, // kiểm soát độ rộng
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            _buildTextRow(ttf, " - Giá mỗi xe: ${_formatCurrency(post.parkingPrice)} VNĐ/xe/tháng.", 10),
            _buildTextRow(ttf, " - Tổng phí giữ xe hàng tháng: ${_formatCurrency(parkingCostTotal)} VNĐ.", 10),

            pw.SizedBox(height: 5),
            pw.Text(
              "Tổng phí dịch vụ cố định hàng tháng (tạm tính): ${_formatCurrency(totalFixedServiceFee)} VNĐ.",
              style: pw.TextStyle(font: ttf, fontSize: 10, fontWeight: pw.FontWeight.bold),
            ),

            pw.SizedBox(height: 10),
            _buildTextRow(ttf, "3. Tiền đặt cọc:", 10),
            _buildTextRow(
              ttf,
              "Bên B đặt cọc: ${_formatCurrency(deposit)} VNĐ. Khoản cọc này sẽ được hoàn lại khi hết hạn hợp đồng nếu không có thiệt hại.",
              10,
            ),

            _buildTextRow(ttf, "4. Hình thức thanh toán:", 10),
            _buildTextRow(
              ttf,
              "Thanh toán bằng tiền mặt hoặc chuyển khoản vào đầu mỗi tháng. Tiền điện nước và các chi phí phát sinh khác thanh toán vào cuối mỗi tháng.",
              10,
            ),

            pw.SizedBox(height: 15),
            _buildSectionTitle(ttf, "Điều 3: Trách nhiệm chung", isUnderline: true),
            _buildTextRow(ttf, " - Hai bên tạo điều kiện cho nhau thực hiện hợp đồng.", 10),
            _buildTextRow(ttf, " - Bên nào vi phạm điều khoản chung thì phải chịu trách nhiệm trước pháp luật.", 10),
            _buildTextRow(ttf, " - Hợp đồng được lập thành 02 bản có giá trị pháp lý như nhau.", 10),
          ],
        ),
      ),
    ),

                    pw.Spacer(), // Đẩy chữ ký xuống dưới cùng trang
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
                      children: [
                        _buildSignatureBlock(ttf, "Đại diện BÊN A", _landlordName),
                        _buildSignatureBlock(ttf, "Đại diện BÊN B", tenantData['name'], signatureBytes: signatureBytes),
                      ],
                    ),
                    pw.SizedBox(height: 50),
                  ]
              );
            }
        )
    );

    // 3. CHUYỂN PDF SANG BASE64 VÀ LƯU VÀO FIRESTORE
    final Uint8List pdfBytes = await pdf.save();
    final String pdfBase64 = base64Encode(pdfBytes);
    await _saveContractMetadata(pdfBase64); // Sử dụng hàm đã sửa

    // Lưu file tạm thời để người dùng xem/chia sẻ ngay
    final output = await getTemporaryDirectory();
    final fileName = "hop_dong_${tenantData['cmnd']}_${DateTime.now().millisecondsSinceEpoch}.pdf";
    final tempFile = File("${output.path}/$fileName");
    await tempFile.writeAsBytes(pdfBytes);

    return tempFile.path;
  }

  // --- HELPER FUNCTIONS ---

  // HÀM HELPER ĐỂ XÂY DỰNG CHỮ KÝ
  pw.Widget _buildSignatureBlock(pw.Font ttf, String title, String name, {Uint8List? signatureBytes}) {
    return pw.Column(
      children: [
        pw.Text(title, style: pw.TextStyle(font: ttf, fontSize: 12, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 5),
        pw.Text("(Ký và ghi rõ họ tên)", style: pw.TextStyle(font: ttf, fontSize: 10)),
        pw.SizedBox(height: 5),
        if (signatureBytes != null)
          pw.Container(
            height: 80,
            width: 150,
            alignment: pw.Alignment.center,
            child: pw.Image(pw.MemoryImage(signatureBytes)),
          )
        else
          pw.SizedBox(height: 80, width: 150), // Khoảng trống cho chữ ký
        pw.Text(name, style: pw.TextStyle(font: ttf, fontSize: 12, fontWeight: pw.FontWeight.bold, decoration: pw.TextDecoration.underline)),
      ],
    );
  }

  // CÁC HÀM HELPER KHÁC (Giữ nguyên)
  pw.Widget _buildSectionTitle(pw.Font ttf, String text, {bool isBold = false, bool isUnderline = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 5),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          font: ttf,
          fontSize: 12,
          fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
          decoration: isUnderline ? pw.TextDecoration.underline : pw.TextDecoration.none,
        ),
      ),
    );
  }

  pw.Widget _buildTextRow(pw.Font ttf, String text, double fontSize, {double paddingLeft = 0, bool isBold = false}) {
    return pw.Padding(
      padding: pw.EdgeInsets.only(bottom: 5, left: paddingLeft),
      child: pw.Text(
        text,
        style: pw.TextStyle(font: ttf, fontSize: fontSize, fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal),
      ),
    );
  }

  pw.Widget _buildSubItem(pw.Font ttf, String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 3, left: 20),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(label, style: pw.TextStyle(font: ttf, fontSize: 11)),
          pw.SizedBox(width: 5),
          pw.Expanded(
            child: pw.Text(
              value,
              style: pw.TextStyle(font: ttf, fontSize: 11, fontWeight: pw.FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildFillableRow(pw.Font ttf, String label, String value, {bool isBlock = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 3, left: 20),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(label, style: pw.TextStyle(font: ttf, fontSize: 11)),
          pw.SizedBox(width: 5),
          pw.Expanded(
            child: pw.Text(
              value,
              textAlign: isBlock ? pw.TextAlign.left : pw.TextAlign.justify,
              style: pw.TextStyle(font: ttf, fontSize: 11, fontWeight: pw.FontWeight.bold, decoration: pw.TextDecoration.underline),
            ),
          ),
        ],
      ),
    );
  }
}