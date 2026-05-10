import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../../widgets/neon_toast.dart';

class TopUpScreen extends StatefulWidget {
  const TopUpScreen({super.key});

  @override
  State<TopUpScreen> createState() => _TopUpScreenState();
}

class _TopUpScreenState extends State<TopUpScreen> {
  final User? user = FirebaseAuth.instance.currentUser;

  // --- CÁC GÓI NẠP XU ---
  final List<Map<String, dynamic>> _coinPackages = [
    {"amount": 100, "price": "19.000đ", "bonus": 0, "color": const Color(0xFF00B0FF), "icon": Icons.monetization_on},
    {"amount": 500, "price": "89.000đ", "bonus": 50, "color": const Color(0xFF00E676), "icon": Icons.diamond},
    {"amount": 1000, "price": "149.000đ", "bonus": 150, "color": const Color(0xFFFFD700), "icon": Icons.star},
    {"amount": 2500, "price": "299.000đ", "bonus": 500, "color": const Color(0xFFFF007F), "icon": Icons.local_fire_department},
  ];

  // --- CÁC GÓI ĐĂNG KÝ VIP ---
  final List<Map<String, dynamic>> _vipPackages = [
    {
      "duration": "1 Tháng", "days": 30, "price": "99.000đ", "color": const Color(0xFF00E676),
      "desc": "10 lượt AI mỗi ngày. Mở khóa toàn bộ tính năng cao cấp."
    },
    {
      "duration": "1 Năm", "days": 365, "price": "599.000đ", "color": const Color(0xFFFFD700),
      "desc": "Tiết kiệm 50%. Sự lựa chọn hoàn hảo cho người học kiên trì!"
    },
  ];

  // =====================================================================
  // API GỌI PYTHON BACKEND ĐỂ GỬI EMAIL HÓA ĐƠN
  // =====================================================================
  Future<void> _sendReceiptEmail(String email, String itemName, String price) async {
    try {
      final String transactionId = "TXN-${DateTime.now().millisecondsSinceEpoch}";

      final response = await http.post(
        Uri.parse('http://127.0.0.1:8000/api/send-receipt'), // Thay IP nếu test trên máy thật
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'email': email,
          'user_name': user?.displayName ?? "Học viên",
          'item_name': itemName,
          'price': price,
          'transaction_id': transactionId
        }),
      );

      if (response.statusCode == 200) {
        debugPrint("Đã gửi yêu cầu email thành công!");
      } else {
        debugPrint("Lỗi gửi mail từ server: ${response.body}");
      }
    } catch (e) {
      debugPrint("Lỗi kết nối server mail: $e");
    }
  }

  // =====================================================================
  // CỔNG THANH TOÁN (MOCKUP PAYMENT GATEWAY)
  // =====================================================================
  void _showPaymentGateway(String itemName, String price, Future<void> Function() onPaymentSuccess) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return _PaymentGatewayWidget(
          itemName: itemName,
          price: price,
          userEmail: user?.email ?? "no-email@example.com",
          onPay: () async {
            Navigator.pop(ctx); // Đóng Cổng thanh toán
            _showProcessingDialog();

            await Future.delayed(const Duration(seconds: 2)); // Giả lập chờ server ngân hàng

            // 1. XỬ LÝ LƯU DATA SAU KHI THANH TOÁN THÀNH CÔNG
            await onPaymentSuccess();

            // 2. GỌI API GỬI EMAIL CHẠY NGẦM (Không dùng await để không làm đơ app)
            _sendReceiptEmail(user?.email ?? "no-email@example.com", itemName, price);

            // 3. HIỆN THÔNG BÁO THÀNH CÔNG
            if (mounted) {
              Navigator.pop(context); // Đóng loading
              _showSuccessDialog("THANH TOÁN THÀNH CÔNG!", "Giao dịch mua $itemName đã hoàn tất.\nBiên lai đã được gửi tới email:\n${user?.email}");
            }
          },
        );
      },
    );
  }

  // CỘNG XU SAU KHI THANH TOÁN THÀNH CÔNG
  Future<void> _processCoinPayment(int totalAmount) async {
    if (user == null) return;
    await FirebaseFirestore.instance.collection('users').doc(user!.uid).update({
      'xu_coin': FieldValue.increment(totalAmount),
    });
  }

  // CỘNG DỒN NGÀY VIP SAU KHI THANH TOÁN THÀNH CÔNG
  Future<void> _processVipSubscription(int daysToAdd, Timestamp? currentExpireTs, bool currentlyVip) async {
    if (user == null) return;
    DateTime newExpireDate;

    // Nếu đang là VIP, lấy ngày hết hạn cũ cộng thêm. Nếu hết hạn hoặc chưa mua, lấy ngày hiện tại cộng thêm.
    if (currentlyVip && currentExpireTs != null && currentExpireTs.toDate().isAfter(DateTime.now())) {
      newExpireDate = currentExpireTs.toDate().add(Duration(days: daysToAdd));
    } else {
      newExpireDate = DateTime.now().add(Duration(days: daysToAdd));
    }

    await FirebaseFirestore.instance.collection('users').doc(user!.uid).update({
      'is_vip': true,
      'vip_expire_date': Timestamp.fromDate(newExpireDate),
    });
  }

  // =====================================================================
  // UI HELPER DIALOGS
  // =====================================================================
  void _showProcessingDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF151515),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: Color(0xFF00B0FF))),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: Color(0xFF00B0FF)),
            const SizedBox(height: 20),
            const Text("Đang xử lý giao dịch...", style: TextStyle(color: Colors.white70)),
            const SizedBox(height: 8),
            Text("Đang gửi biên lai tới: ${user?.email}", style: const TextStyle(color: Colors.white38, fontSize: 12), textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }

  void _showSuccessDialog(String title, String message) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF151515),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: Color(0xFFFFD700), width: 2)),
        title: Column(
          children: [
            const Icon(Icons.check_circle, color: Color(0xFF00E676), size: 60),
            const SizedBox(height: 16),
            Text(title, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
          ],
        ),
        content: Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Color(0xFFFFD700), fontSize: 14, fontWeight: FontWeight.bold, height: 1.5),
        ),
        actions: [
          Center(
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFFD700),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () => Navigator.pop(ctx),
              child: const Text("TUYỆT VỜI", style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
            ),
          )
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (user == null) return const Scaffold(body: Center(child: Text("Vui lòng đăng nhập")));

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      appBar: AppBar(
        leading: IconButton(icon: const Icon(Icons.arrow_back, color: Colors.white), onPressed: () => Navigator.pop(context)),
        title: const Text('CỬA HÀNG & DỊCH VỤ', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFFFFD700), letterSpacing: 1.5)),
        backgroundColor: const Color(0xFF151515),
        elevation: 0,
        centerTitle: true,
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance.collection('users').doc(user!.uid).snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator(color: Color(0xFFFFD700)));

          var userData = snapshot.data!.data() as Map<String, dynamic>? ?? {};
          int currentXu = userData['xu_coin'] ?? 0;

          // --- LOGIC KIỂM TRA NGÀY HẾT HẠN VIP ---
          Timestamp? expireTs = userData['vip_expire_date'];
          bool isVip = userData['is_vip'] ?? false;
          int remainingDays = 0;

          if (expireTs != null) {
            DateTime expireDate = expireTs.toDate();
            if (expireDate.isAfter(DateTime.now())) {
              isVip = true;
              remainingDays = expireDate.difference(DateTime.now()).inDays;
            } else {
              isVip = false; // Đã hết hạn
            }
          } else {
            isVip = false;
          }

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 800),
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  children: [
                    // --- THẺ TRẠNG THÁI HIỆN TẠI ---
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
                      decoration: BoxDecoration(
                        color: const Color(0xFF151515),
                        border: const Border(bottom: BorderSide(color: Colors.white10)),
                        boxShadow: [BoxShadow(color: const Color(0xFFFFD700).withOpacity(0.05), blurRadius: 20)],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          Column(
                            children: [
                              const Text("SỐ DƯ XU", style: TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.bold)),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  const Icon(Icons.toll, color: Color(0xFFFFD700), size: 28),
                                  const SizedBox(width: 8),
                                  Text("$currentXu", style: const TextStyle(color: Color(0xFFFFD700), fontSize: 32, fontWeight: FontWeight.w900)),
                                ],
                              ),
                            ],
                          ),
                          Container(width: 1, height: 50, color: Colors.white24),
                          Column(
                            children: [
                              const Text("HẠNG THÀNH VIÊN", style: TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.bold)),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Icon(isVip ? Icons.workspace_premium : Icons.person, color: isVip ? const Color(0xFFFFD700) : Colors.white54, size: 28),
                                  const SizedBox(width: 8),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(isVip ? "PREMIUM (VIP)" : "HỌC VIÊN CƠ BẢN", style: TextStyle(color: isVip ? const Color(0xFFFFD700) : Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                                      if (isVip)
                                        Text("Còn lại: $remainingDays ngày", style: const TextStyle(color: Color(0xFF00E676), fontSize: 12, fontWeight: FontWeight.bold)),
                                    ],
                                  ),
                                ],
                              ),
                            ],
                          )
                        ],
                      ),
                    ),

                    Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // --- MỤC 1: ĐĂNG KÝ VIP ---
                          const Row(
                            children: [
                              Icon(Icons.stars, color: Color(0xFFFFD700)),
                              SizedBox(width: 8),
                              Text("NÂNG CẤP VIP", style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                            ],
                          ),
                          const SizedBox(height: 8),
                          const Text("Bạn có thể mua nhiều lần để cộng dồn ngày VIP.", style: TextStyle(color: Colors.white54, fontSize: 14)),
                          const SizedBox(height: 16),

                          ..._vipPackages.map((vip) {
                            return Container(
                              margin: const EdgeInsets.only(bottom: 16),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(colors: [const Color(0xFF1E1E1E), vip['color'].withOpacity(0.1)]),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: vip['color'].withOpacity(0.5), width: 2),
                              ),
                              child: ListTile(
                                contentPadding: const EdgeInsets.all(20),
                                title: Text(vip['duration'], style: TextStyle(color: vip['color'], fontSize: 20, fontWeight: FontWeight.bold)),
                                subtitle: Padding(
                                  padding: const EdgeInsets.only(top: 8.0),
                                  child: Text(vip['desc'], style: const TextStyle(color: Colors.white70, fontSize: 14)),
                                ),
                                trailing: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: vip['color'],
                                    foregroundColor: Colors.black,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  ),
                                  onPressed: () => _showPaymentGateway(
                                      "Gói VIP ${vip['duration']}",
                                      vip['price'],
                                          () => _processVipSubscription(vip['days'], expireTs, isVip)
                                  ),
                                  child: Text(vip['price'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                ),
                              ),
                            );
                          }),

                          const SizedBox(height: 48),

                          // --- MỤC 2: MUA XU LẺ ---
                          const Row(
                            children: [
                              Icon(Icons.account_balance_wallet, color: Color(0xFF00B0FF)),
                              SizedBox(width: 8),
                              Text("NẠP XU (COINS)", style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                            ],
                          ),
                          const SizedBox(height: 16),

                          ..._coinPackages.map((pkg) {
                            return Container(
                              margin: const EdgeInsets.only(bottom: 16),
                              decoration: BoxDecoration(
                                color: const Color(0xFF1E1E1E),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: pkg['color'].withOpacity(0.3), width: 1),
                              ),
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                                leading: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(color: pkg['color'].withOpacity(0.2), shape: BoxShape.circle),
                                  child: Icon(pkg['icon'], color: pkg['color'], size: 28),
                                ),
                                title: Row(
                                  children: [
                                    Text("${pkg['amount']} Xu", style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                                    if (pkg['bonus'] > 0) ...[
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(color: const Color(0xFFFF1744), borderRadius: BorderRadius.circular(8)),
                                        child: Text("+${pkg['bonus']}", style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                                      )
                                    ]
                                  ],
                                ),
                                trailing: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.transparent,
                                    side: BorderSide(color: pkg['color']),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  ),
                                  onPressed: () => _showPaymentGateway(
                                      "${pkg['amount'] + pkg['bonus']} Xu",
                                      pkg['price'],
                                          () => _processCoinPayment(pkg['amount'] + pkg['bonus'])
                                  ),
                                  child: Text(pkg['price'], style: TextStyle(color: pkg['color'], fontWeight: FontWeight.bold, fontSize: 16)),
                                ),
                              ),
                            );
                          }),
                        ],
                      ),
                    )
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

// =====================================================================
// WIDGET BOTTOM SHEET: GIAO DIỆN CỔNG THANH TOÁN
// =====================================================================
class _PaymentGatewayWidget extends StatefulWidget {
  final String itemName;
  final String price;
  final String userEmail;
  final VoidCallback onPay;

  const _PaymentGatewayWidget({required this.itemName, required this.price, required this.userEmail, required this.onPay});

  @override
  State<_PaymentGatewayWidget> createState() => _PaymentGatewayWidgetState();
}

class _PaymentGatewayWidgetState extends State<_PaymentGatewayWidget> {
  final _formKey = GlobalKey<FormState>();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      decoration: const BoxDecoration(
        color: Color(0xFF151515),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: DefaultTabController(
        length: 2,
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Colors.white10))),
              child: Row(
                children: [
                  const Icon(Icons.security, color: Color(0xFF00E676)),
                  const SizedBox(width: 8),
                  const Text("THANH TOÁN AN TOÀN", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                  const Spacer(),
                  IconButton(icon: const Icon(Icons.close, color: Colors.white54), onPressed: () => Navigator.pop(context)),
                ],
              ),
            ),
            const TabBar(
              indicatorColor: Color(0xFF00B0FF),
              labelColor: Color(0xFF00B0FF),
              unselectedLabelColor: Colors.white54,
              tabs: [
                Tab(icon: Icon(Icons.qr_code_2), text: "Chuyển khoản QR"),
                Tab(icon: Icon(Icons.credit_card), text: "Thẻ Tín Dụng"),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _buildQrTab(),
                  _buildCreditCardTab(),
                ],
              ),
            )
          ],
        ),
      ),
    );
  }

  Widget _buildQrTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const Text("Quét mã QR qua ứng dụng ngân hàng", style: TextStyle(color: Colors.white70)),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
            // Mã QR giả - Dùng icon thay thế
            child: const Icon(Icons.qr_code_2, size: 200, color: Colors.black87),
          ),
          const SizedBox(height: 24),
          _buildBankInfoRow("Ngân hàng:", "Vietcombank (VCB)"),
          _buildBankInfoRow("Số tài khoản:", "10123456789"),
          _buildBankInfoRow("Chủ tài khoản:", "CTY TNHH ADAPTIVE LEARNING"),
          _buildBankInfoRow("Số tiền:", widget.price, isHighlight: true),
          _buildBankInfoRow("Nội dung:", "PAY ${widget.userEmail.split('@')[0].toUpperCase()}", isHighlight: true),

          const SizedBox(height: 32),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF00B0FF), padding: const EdgeInsets.symmetric(vertical: 16)),
              onPressed: widget.onPay, // Giả lập bấm xác nhận là thanh toán luôn
              child: const Text("TÔI ĐÃ CHUYỂN KHOẢN", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
            ),
          )
        ],
      ),
    );
  }

  Widget _buildCreditCardTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Thanh toán an toàn cho ${widget.itemName}", style: const TextStyle(color: Colors.white70)),
            const SizedBox(height: 24),

            const Text("Số thẻ tín dụng", style: TextStyle(color: Colors.white54)),
            const SizedBox(height: 8),
            TextFormField(
              keyboardType: TextInputType.number,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                filled: true, fillColor: const Color(0xFF1E1E1E),
                prefixIcon: const Icon(Icons.credit_card, color: Colors.white54),
                hintText: "Nhập 16 số trên thẻ", hintStyle: const TextStyle(color: Colors.white24),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
              validator: (value) {
                if (value == null || value.length < 16) return "Vui lòng nhập đủ 16 số hợp lệ";
                return null;
              },
            ),

            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text("Ngày hết hạn", style: TextStyle(color: Colors.white54)),
                      const SizedBox(height: 8),
                      TextFormField(
                        keyboardType: TextInputType.datetime,
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          filled: true, fillColor: const Color(0xFF1E1E1E),
                          hintText: "MM/YY", hintStyle: const TextStyle(color: Colors.white24),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                        ),
                        validator: (value) => value!.isEmpty ? "Lỗi" : null,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text("Mã CVV", style: TextStyle(color: Colors.white54)),
                      const SizedBox(height: 8),
                      TextFormField(
                        keyboardType: TextInputType.number,
                        obscureText: true,
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          filled: true, fillColor: const Color(0xFF1E1E1E),
                          hintText: "123", hintStyle: const TextStyle(color: Colors.white24),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                        ),
                        validator: (value) => value!.length < 3 ? "Lỗi" : null,
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF00B0FF), padding: const EdgeInsets.symmetric(vertical: 16)),
                onPressed: () {
                  // Chỉ cần nhập đại thông tin là pass (Mockup)
                  if (_formKey.currentState!.validate()) {
                    widget.onPay();
                  }
                },
                child: Text("THANH TOÁN ${widget.price}", style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
              ),
            )
          ],
        ),
      ),
    );
  }

  Widget _buildBankInfoRow(String label, String value, {bool isHighlight = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.white54, fontSize: 14)),
          Text(value, style: TextStyle(color: isHighlight ? const Color(0xFFFFD700) : Colors.white, fontSize: 14, fontWeight: isHighlight ? FontWeight.bold : FontWeight.normal)),
        ],
      ),
    );
  }
}