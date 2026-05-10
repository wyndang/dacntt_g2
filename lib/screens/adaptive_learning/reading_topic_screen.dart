import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../../services/firestore_service.dart';
import '../../widgets/neon_toast.dart';
import '../../widgets/neon_button.dart';
import '../../widgets/app_drawer.dart';
import 'reading_quiz_screen.dart';

class ReadingTopicScreen extends StatefulWidget {
  const ReadingTopicScreen({super.key});

  @override
  State<ReadingTopicScreen> createState() => _ReadingTopicScreenState();
}

class _ReadingTopicScreenState extends State<ReadingTopicScreen> with SingleTickerProviderStateMixin {
  final TextEditingController _customTopicController = TextEditingController();
  String _selectedTopic = "";
  bool _isLoading = false;
  late TabController _tabController;

  final List<String> _suggestedTopics = [
    "Technology & Software Engineering",
    "Psychological Horror & Mystery",
    "Global Environment Issues",
    "Business & Economics",
  ];

  // --- CÁC BIẾN MỚI (ĐÃ BỎ PHÂN TRANG) ---
  List<Map<String, dynamic>> _libraryData = [];
  Map<String, Map<String, dynamic>> _userScores = {}; // Biến này rất quan trọng để không bị lỗi undefined
  bool _isLoadingLibrary = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadData(); // Tải dữ liệu ngay khi mở màn hình
  }

  @override
  void dispose() {
    _tabController.dispose();
    _customTopicController.dispose();
    super.dispose();
  }

  // --- HÀM TẢI ĐỒNG THỜI BÀI ĐỌC VÀ ĐIỂM SỐ ---
  Future<void> _loadData() async {
    if (!mounted) return;
    setState(() => _isLoadingLibrary = true);

    await Future.wait([
      _fetchLibraryData(),
      _fetchUserScores(),
    ]);

    if (mounted) setState(() => _isLoadingLibrary = false);
  }

  // Lấy danh sách bài đọc từ Python Backend
  Future<void> _fetchLibraryData() async {
    try {
      final response = await http.get(Uri.parse('http://127.0.0.1:8000/api/reading-library'));
      if (response.statusCode == 200) {
        final jsonResponse = jsonDecode(utf8.decode(response.bodyBytes));
        _libraryData = List<Map<String, dynamic>>.from(jsonResponse['data'] ?? []);
      }
    } catch (e) {
      debugPrint("Backend connection error: $e");
    }
  }

  // Lấy điểm số từ Firebase
  Future<void> _fetchUserScores() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      _userScores = {};
      return;
    }

    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('reading_scores')
          .get();

      Map<String, Map<String, dynamic>> tempScores = {};
      for (var doc in snapshot.docs) {
        tempScores[doc.id] = {
          'score': doc.data()['score'] ?? 0,
          'total': doc.data()['total'] ?? 0,
        };
      }
      _userScores = tempScores;
    } catch (e) {
      debugPrint("Error fetching scores: $e");
      _userScores = {};
    }
  }

  // --- HÀM TẠO BÀI ĐỌC (ĐÃ FIX LỖI 422 UNPROCESSABLE ENTITY) ---
  Future<void> _generateReading() async {
    String finalTopic = _customTopicController.text.trim().isNotEmpty
        ? _customTopicController.text.trim()
        : _selectedTopic;

    if (finalTopic.isEmpty) {
      showNeonToast(context, 'Please select or enter a topic!', isSuccess: false);
      return;
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    // 1. KIỂM TRA LƯỢT SỬ DỤNG AI TRƯỚC KHI CHẠY
    bool canUse = await FirestoreService().checkAndConsumeAiQuota(user.uid);
    if (!canUse) {
      if (mounted) _showPremiumDialog(user.uid);
      return;
    }

    setState(() => _isLoading = true);

    try {
      String currentLevel = "B1";
      int currentModule = 1;

      final doc = await FirestoreService().getUserProfile(user.uid);
      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>;
        currentLevel = data['current_cefr_level'] ?? "B1";

        // Lấy module hiện tại để tìm từ vựng đang học
        Map<String, dynamic> progress = data['module_progress'] != null
            ? Map<String, dynamic>.from(data['module_progress']) : {};
        currentModule = progress[currentLevel] ?? 1;
      }

      // Lấy danh sách từ vựng hay quên (Smart Review) để nhét vào bài đọc
      List<String> targetWords = await FirestoreService()
          .getWordsForAdaptiveReading(user.uid, currentLevel, currentModule);

      // GỬI LÊN PYTHON ĐÚNG CHUẨN READING_REQUEST SCHEMA (FIX LỖI 422)
      final response = await http.post(
        Uri.parse('http://127.0.0.1:8000/quiz/generate-reading'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'uid': user.uid,                   // Bổ sung uid
          'cefr_level': currentLevel,        // Đổi tên từ 'level' thành 'cefr_level'
          'topic': finalTopic,
          'target_words': targetWords        // Bổ sung danh sách từ vựng mục tiêu
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        if (mounted) {
          Navigator.push(context, MaterialPageRoute(builder: (_) => ReadingQuizScreen(readingData: data)));
        }
      } else {
        if (mounted) showNeonToast(context, 'AI Server is busy (Code: ${response.statusCode}). Try again later!', isSuccess: false);
        print("Lỗi từ server: ${response.body}"); // In ra log để dễ debug nếu còn lỗi
      }
    } catch (e) {
      if (mounted) showNeonToast(context, 'AI Backend connection error.', isSuccess: false);
      print("Lỗi call API: $e");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // --- BẢNG THÔNG BÁO PREMIUM (MỜI NẠP TIỀN) ---
  void _showPremiumDialog(String uid) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF151515),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Color(0xFFD500F9), width: 2),
        ),
        title: const Row(
          children: [
            Icon(Icons.diamond, color: Color(0xFF00E676), size: 28),
            SizedBox(width: 10),
            Text("Out of Energy!", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ],
        ),
        content: const Text(
          "Bạn đã dùng hết năng lượng AI hôm nay.\n\nMua thêm năng lượng hoặc nâng cấp VIP để trải nghiệm không giới hạn!",
          style: TextStyle(color: Colors.white70, fontSize: 16),
        ),
        actionsPadding: const EdgeInsets.all(16),
        actions: [
          // Nút mua lẻ
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Color(0xFFD500F9)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () async {
              bool success = await FirestoreService().buyExtraAiQuota(uid, 10); // Giá: 10 Xu
              if (mounted) Navigator.pop(ctx);
              if (success) {
                if (mounted) showNeonToast(context, "Đã nạp thêm 1 năng lượng AI!", isSuccess: true);
              } else {
                if (mounted) showNeonToast(context, "Bạn không đủ Xu!", isSuccess: false);
              }
            },
            child: const Text("Mua 1 lượt (10 Xu)", style: TextStyle(color: Color(0xFFD500F9))),
          ),

          // Nút nâng cấp VIP
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF00E676),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () async {
              bool success = await FirestoreService().upgradeToVIP(uid, 200); // Giá VIP: 200 Xu
              if (mounted) Navigator.pop(ctx);
              if (success) {
                if (mounted) showNeonToast(context, "Nâng cấp VIP Thành Công! Quota: 10/ngày.", isSuccess: true);
              } else {
                if (mounted) showNeonToast(context, "Bạn không đủ Xu!", isSuccess: false);
              }
            },
            child: const Text("Lên VIP (200 Xu)", style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      drawer: const AppDrawer(),
      appBar: AppBar(
        title: const Text('ADAPTIVE READING', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFFD500F9))),
        backgroundColor: const Color(0xFF151515),
        elevation: 0,
        centerTitle: true,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: const Color(0xFFD500F9),
          labelColor: const Color(0xFFD500F9),
          unselectedLabelColor: Colors.white54,
          tabs: const [
            Tab(text: "AI GENERATOR", icon: Icon(Icons.auto_awesome)),
            Tab(text: "READING LIBRARY", icon: Icon(Icons.library_books)),
          ],
        ),
      ),
      body: SafeArea(
        child: TabBarView(
          controller: _tabController,
          children: [
            _buildAiGenerationTab(),
            _buildOfflineLibraryTab(),
          ],
        ),
      ),
    );
  }

  Widget _buildAiGenerationTab() {
    if (_isLoading) {
      return const Center(child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(color: Color(0xFFD500F9)),
          SizedBox(height: 16),
          Text("AI is writing a unique story for you...\nThis might take a few seconds.", textAlign: TextAlign.center, style: TextStyle(color: Colors.white54, fontStyle: FontStyle.italic))
        ],
      ));
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text("Choose a Topic", textAlign: TextAlign.center, style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white)),
              const SizedBox(height: 32),
              Wrap(
                spacing: 12, runSpacing: 12, alignment: WrapAlignment.center,
                children: _suggestedTopics.map((topic) {
                  bool isSelected = _selectedTopic == topic;
                  return GestureDetector(
                    onTap: () => setState(() { _selectedTopic = topic; _customTopicController.clear(); }),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      decoration: BoxDecoration(
                        color: isSelected ? const Color(0xFFD500F9).withOpacity(0.2) : const Color(0xFF1E1E1E),
                        border: Border.all(color: isSelected ? const Color(0xFFD500F9) : Colors.white10),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(topic, style: TextStyle(color: isSelected ? const Color(0xFFD500F9) : Colors.white70)),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 32),
              TextField(
                controller: _customTopicController,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: "Or enter your own topic...",
                  hintStyle: const TextStyle(color: Colors.white38),
                  filled: true, fillColor: const Color(0xFF1E1E1E),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 40),
              NeonButton(text: "START WITH AI", onPressed: _generateReading),
            ],
          ),
        ),
      ),
    );
  }

  // --- HÀM HỖ TRỢ CHỌN MÀU THEO LEVEL ---
  Color _getLevelColor(String level) {
    switch (level.toUpperCase()) {
      case "A1": return const Color(0xFFFF5252);
      case "A2": return const Color(0xFFFF9100);
      case "B1": return const Color(0xFF00E676);
      case "B2": return const Color(0xFF00B0FF);
      default: return const Color(0xFFD500F9);
    }
  }

  Widget _buildOfflineLibraryTab() {
    if (_isLoadingLibrary) {
      return const Center(child: CircularProgressIndicator(color: Color(0xFFD500F9)));
    }

    if (_libraryData.isEmpty) {
      return const Center(child: Text("No readings available at the moment.", style: TextStyle(color: Colors.white54)));
    }

    Map<String, List<Map<String, dynamic>>> grouped = {};
    for (var item in _libraryData) {
      grouped.putIfAbsent(item['level'], () => []).add(item);
    }

    // Danh sách Level hiển thị (Tới B2 theo yêu cầu)
    List<String> levels = ["A1", "A2", "B1", "B2"];

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800),
        child: ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: levels.length,
          itemBuilder: (context, index) {
            String lvl = levels[index];
            var topics = grouped[lvl] ?? [];
            if (topics.isEmpty) return const SizedBox.shrink();

            Color levelColor = _getLevelColor(lvl);

            return Card(
              color: const Color(0xFF151515),
              margin: const EdgeInsets.only(bottom: 16),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: levelColor.withOpacity(0.3), width: 1)
              ),
              child: ExpansionTile(
                title: Text("Level $lvl", style: TextStyle(color: levelColor, fontWeight: FontWeight.bold, fontSize: 20)),
                iconColor: levelColor,
                collapsedIconColor: Colors.white54,
                children: topics.map((t) => ExpansionTile(
                  title: Text(t['topic'], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500)),
                  iconColor: Colors.white,
                  collapsedIconColor: Colors.white54,
                  children: (t['articles'] as List).map((art) {

                    // --- BẢO VỆ LỖI UNDEFINED & XỬ LÝ ĐIỂM SỐ ---
                    String title = art['title']?.toString() ?? 'Unknown Article';

                    bool isCompleted = _userScores.containsKey(title);
                    int score = 0;
                    int total = 0;

                    if (isCompleted && _userScores[title] != null) {
                      score = int.tryParse(_userScores[title]!['score'].toString()) ?? 0;
                      total = int.tryParse(_userScores[title]!['total'].toString()) ?? 0;
                    }

                    bool isPerfect = score == total && total > 0;
                    // ------------------------------------------

                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 32, vertical: 8),
                      leading: Icon(
                        isCompleted ? (isPerfect ? Icons.verified : Icons.check_circle_outline) : Icons.article_outlined,
                        color: isCompleted ? (isPerfect ? const Color(0xFFFFD700) : levelColor) : Colors.white38,
                        size: 28,
                      ),
                      title: Text(title, style: TextStyle(color: isCompleted ? Colors.white : Colors.white70, fontWeight: isCompleted ? FontWeight.bold : FontWeight.normal)),

                      subtitle: isCompleted
                          ? Text("Score: $score/$total", style: TextStyle(color: isPerfect ? const Color(0xFFFFD700) : levelColor, fontSize: 12))
                          : const Text("Not attempted yet", style: TextStyle(color: Colors.white38, fontSize: 12)),

                      trailing: const Icon(Icons.play_circle_fill, color: Colors.white24),
                      onTap: () async {
                        // Đi tới màn hình làm bài, sau khi pop (quay lại) thì gọi loadData để cập nhật điểm ngay
                        await Navigator.push(context, MaterialPageRoute(builder: (_) => ReadingQuizScreen(readingData: art)));
                        _loadData();
                      },
                    );
                  }).toList(),
                )).toList(),
              ),
            );
          },
        ),
      ),
    );
  }
}