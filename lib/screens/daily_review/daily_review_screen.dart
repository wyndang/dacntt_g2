import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flip_card/flip_card.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import '../../services/firestore_service.dart';
import '../../widgets/neon_toast.dart';
import '../dashboard/dashboard_screen.dart';

class DailyReviewScreen extends StatefulWidget {
  final bool isPopup;
  const DailyReviewScreen({super.key, this.isPopup = false});

  @override
  State<DailyReviewScreen> createState() => _DailyReviewScreenState();
}

class _DailyReviewScreenState extends State<DailyReviewScreen> {
  List<Map<String, dynamic>> _dailyWords = [];
  bool _isLoading = true;
  final PageController _pageController = PageController();
  final FlutterTts flutterTts = FlutterTts();
  int _currentIndex = 0;

  // Map lưu trữ đánh giá: { wordId : quality }
  // Để tô màu nút người dùng đã chọn và làm xám các nút còn lại
  final Map<String, int> _reviewedRatings = {};

  @override
  void initState() {
    super.initState();
    _initTts();
    _fetchDailyWords();
  }

  Future<void> _initTts() async {
    await flutterTts.setLanguage("en-US");
    await flutterTts.setSpeechRate(0.5);
  }

  Future<void> _fetchDailyWords() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      // 1. Fetch lấy level của user trước
      String level = "A2"; // Mặc định dự phòng
      final doc = await FirestoreService().getUserProfile(user.uid);
      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>;
        level = data['current_cefr_level'] ?? "A2";
      }

      // 2. Chèn level vào URL (Lưu ý: Backend Python của bạn cần được chỉnh sửa để get parameter '?cefr_level=' này)
      final url = Uri.parse('http://127.0.0.1:8000/word/daily/${user.uid}?cefr_level=$level');
      final response = await http.get(url).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        if(mounted) {
          setState(() {
            _dailyWords = List<Map<String, dynamic>>.from(data['words']);
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      if (mounted) showNeonToast(context, 'Network Error. Could not load daily words.', isSuccess: false);
      if(mounted) setState(() => _isLoading = false);
    }
  }

  // HỘP THOẠI THÔNG BÁO KHI HOÀN THÀNH TOÀN BỘ DAILY REVIEW
  void _showCompletionDialog() {
    showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) {
          return AlertDialog(
            backgroundColor: const Color(0xFF151515),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: Color(0xFF00E676), width: 2)),
            title: const Text('DAILY GOAL REACHED!', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF00E676), fontWeight: FontWeight.bold, letterSpacing: 1.2)),
            content: const Text(
              'Great job! You have successfully reviewed and rated all the AI-generated words for today.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70, fontSize: 16, height: 1.5),
            ),
            actionsAlignment: MainAxisAlignment.center,
            actions: [
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF00E676),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () {
                  Navigator.pop(context); // Đóng Dialog
                  _safeClose(); // Xử lý thoát tùy theo đang ở dạng Popup hay Fullscreen
                },
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                  child: Text('CONTINUE', style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          );
        }
    );
  }

  Future<void> _rateWord(int quality) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || _dailyWords.isEmpty) return;

    final wordData = _dailyWords[_currentIndex];
    final wordId = wordData['id'];

    setState(() {
      // Lưu lại kết quả đánh giá (khóa nút)
      _reviewedRatings[wordId] = quality;

      // Nếu đã đánh giá xong TẤT CẢ các thẻ bài -> Hiện thông báo
      if (_reviewedRatings.length == _dailyWords.length) {
        _showCompletionDialog();
      }
      // Nếu chưa hết thì tự động lướt sang thẻ tiếp theo
      else if (_currentIndex < _dailyWords.length - 1) {
        _pageController.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
      }
    });

    FirestoreService().incrementDailyWordsLearned(user.uid);

    try {
      await http.post(
        Uri.parse('http://127.0.0.1:8000/word/review'),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "user_id": user.uid,
          "word_id": wordId,
          "quality": quality,
          "word_data": wordData
        }),
      );
    } catch (e) {
      print("Error saving rating");
    }
  }

  void _safeClose() {
    if (widget.isPopup) {
      Navigator.of(context, rootNavigator: true).pop();
    } else {
      if (Navigator.canPop(context)) {
        Navigator.pop(context);
      } else {
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const DashboardScreen()));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: widget.isPopup ? Colors.transparent : const Color(0xFF0A0A0A),
        body: Center(
          // CẬP NHẬT GIAO DIỆN LOADING SINH ĐỘNG THAY VÌ CHỈ CÓ DẤU XOAY
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: const [
              CircularProgressIndicator(color: Color(0xFF00B0FF)),
              SizedBox(height: 24),
              Text(
                'AI is analyzing your level\nand generating today\'s vocabulary...',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70, fontSize: 16, height: 1.5, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: widget.isPopup ? const Color(0xFF151515) : const Color(0xFF0A0A0A),
      appBar: AppBar(
        automaticallyImplyLeading: !widget.isPopup,
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text('DAILY REVIEW (AI GENERATED)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        actions: [
          IconButton(icon: const Icon(Icons.close, color: Colors.white54, size: 28), onPressed: _safeClose),
        ],
      ),
      body: _dailyWords.isEmpty
          ? const Center(child: Text('No words generated.', style: TextStyle(color: Colors.white)))
          : SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 20),
            Text('Card ${_currentIndex + 1} of ${_dailyWords.length}', style: const TextStyle(color: Colors.white54, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            const Text('Swipe left/right to view previous cards', style: TextStyle(color: Colors.white38, fontSize: 12)),
            const SizedBox(height: 20),
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                onPageChanged: (index) => setState(() => _currentIndex = index),
                itemCount: _dailyWords.length,
                itemBuilder: (context, index) {
                  return _buildFlipCard(_dailyWords[index]);
                },
              ),
            ),
            const SizedBox(height: 20),

            // LOGIC MÀU SẮC ĐÁNH GIÁ (Rate Button)
            _buildRatingSection(),

            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildRatingSection() {
    final currentWordId = _dailyWords[_currentIndex]['id'];
    final bool hasRated = _reviewedRatings.containsKey(currentWordId);
    final int ratedQuality = _reviewedRatings[currentWordId] ?? -1;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 12.0),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 12,
        runSpacing: 12,
        children: [
          _buildRatingButton('HARD', const Color(0xFFFF9100), 2, hasRated, ratedQuality),
          _buildRatingButton('GOOD', const Color(0xFF00E676), 4, hasRated, ratedQuality),
          _buildRatingButton('EASY', const Color(0xFF00B0FF), 5, hasRated, ratedQuality),
        ],
      ),
    );
  }

  Widget _buildRatingButton(String label, Color baseColor, int buttonQuality, bool hasRated, int ratedQuality) {
    // Nếu đã đánh giá: Nút được chọn sẽ giữ màu gốc, nút không được chọn bị làm xám.
    bool isSelected = hasRated && (ratedQuality == buttonQuality);
    bool isDimmed = hasRated && !isSelected;

    Color displayColor = isDimmed ? Colors.grey : baseColor;
    Color displayBorderColor = isDimmed ? Colors.grey.withOpacity(0.3) : baseColor.withOpacity(0.5);
    Color displayBgColor = isDimmed ? Colors.transparent : baseColor.withOpacity(0.1);

    return InkWell(
      // Chỉ cho phép bấm nếu chưa từng đánh giá từ này
      onTap: hasRated ? null : () => _rateWord(buttonQuality),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 100,
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
            color: displayBgColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: displayBorderColor, width: 1.5)
        ),
        child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: displayColor,
              fontWeight: FontWeight.bold,
              decoration: isDimmed ? TextDecoration.lineThrough : null, // Gạch ngang chữ nếu bị mờ
            )
        ),
      ),
    );
  }

  Widget _buildFlipCard(Map<String, dynamic> wordData) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500, minHeight: 350, maxHeight: 400),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: FlipCard(
            direction: FlipDirection.HORIZONTAL,
            front: _buildFront(wordData),
            back: _buildBack(wordData),
          ),
        ),
      ),
    );
  }

  Widget _buildFront(Map<String, dynamic> wordData) {
    return Container(
      decoration: BoxDecoration(color: const Color(0xFF151515), borderRadius: BorderRadius.circular(24), border: Border.all(color: const Color(0xFFFF007F).withOpacity(0.5), width: 2)),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('TAP TO FLIP', style: TextStyle(color: Colors.white38, letterSpacing: 2, fontSize: 12)),
            const SizedBox(height: 20),
            Text(wordData['word'], textAlign: TextAlign.center, style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w900, color: Colors.white)),
          ],
        ),
      ),
    );
  }

  Widget _buildBack(Map<String, dynamic> wordData) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(color: const Color(0xFF1E1E1E), borderRadius: BorderRadius.circular(24), border: Border.all(color: const Color(0xFFD500F9).withOpacity(0.5), width: 2)),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Expanded(child: Text(wordData['word'], textAlign: TextAlign.center, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.white))),
                IconButton(icon: const Icon(Icons.volume_up, color: Color(0xFF00E676)), onPressed: () => flutterTts.speak(wordData['word']))
              ],
            ),
            Text(wordData['pronunciation'] ?? '', textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, color: Colors.white54, fontStyle: FontStyle.italic)),
            const SizedBox(height: 20),
            Text(wordData['meaning'] ?? '', textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, color: Color(0xFF00E676), fontWeight: FontWeight.w500)),
            const SizedBox(height: 24),
            if (wordData['ai_example'] != null)
              Text('"${wordData['ai_example']}"', style: const TextStyle(color: Colors.white, fontSize: 15, fontStyle: FontStyle.italic)),
          ],
        ),
      ),
    );
  }
}