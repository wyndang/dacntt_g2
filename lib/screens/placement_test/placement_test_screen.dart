import 'dart:math';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:confetti/confetti.dart';
import '../../services/firestore_service.dart';
import '../../widgets/neon_toast.dart';
import '../../widgets/neon_button.dart';
import '../dashboard/dashboard_screen.dart';

class PlacementTestScreen extends StatefulWidget {
  const PlacementTestScreen({super.key});

  @override
  State<PlacementTestScreen> createState() => _PlacementTestScreenState();
}

class _PlacementTestScreenState extends State<PlacementTestScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  final User? currentUser = FirebaseAuth.instance.currentUser;

  final FlutterTts flutterTts = FlutterTts();
  final TextEditingController _textController = TextEditingController();
  late ConfettiController _confettiController;

  int _currentIndex = 0;
  int _score = 0;
  bool _isFinished = false;
  String _calculatedLevel = "A1";

  // Dữ liệu câu hỏi giữ nguyên
  final List<Map<String, dynamic>> _questions = [
    {'type': 'multiple_choice', 'q': 'She ___ a student.', 'options': ['is', 'are', 'am', 'be'], 'ans': 'is'},
    {'type': 'listening', 'q': 'Nghe và gõ lại từ vựng chính xác:', 'audio_text': 'apple', 'ans': 'apple'},
    {'type': 'multiple_choice', 'q': 'I always ___ coffee in the morning.', 'options': ['drink', 'drinks', 'drank', 'drunk'], 'ans': 'drink'},
    {'type': 'listening', 'q': 'Nghe và gõ lại từ vựng chính xác:', 'audio_text': 'family', 'ans': 'family'},
    {'type': 'multiple_choice', 'q': 'They ___ to the cinema yesterday.', 'options': ['go', 'went', 'gone', 'going'], 'ans': 'went'},
    {'type': 'listening', 'q': 'Nghe và gõ lại từ vựng chính xác:', 'audio_text': 'weather', 'ans': 'weather'},
    {'type': 'multiple_choice', 'q': 'I am ___ than my brother.', 'options': ['tall', 'taller', 'tallest', 'more tall'], 'ans': 'taller'},
    {'type': 'listening', 'q': 'Nghe và gõ lại từ vựng chính xác:', 'audio_text': 'airport', 'ans': 'airport'},
    {'type': 'multiple_choice', 'q': 'If I ___ you, I would study harder.', 'options': ['am', 'was', 'were', 'been'], 'ans': 'were'},
    {'type': 'listening', 'q': 'Nghe và gõ lại từ vựng chính xác:', 'audio_text': 'knowledge', 'ans': 'knowledge'},
    {'type': 'multiple_choice', 'q': 'I have been living here ___ 5 years.', 'options': ['since', 'for', 'in', 'ago'], 'ans': 'for'},
    {'type': 'listening', 'q': 'Nghe và gõ lại từ vựng chính xác:', 'audio_text': 'environment', 'ans': 'environment'},
    {'type': 'multiple_choice', 'q': 'By next year, she ___ her degree.', 'options': ['will finish', 'will have finished', 'finishes', 'finished'], 'ans': 'will have finished'},
    {'type': 'listening', 'q': 'Nghe và gõ lại từ vựng chính xác:', 'audio_text': 'entrepreneur', 'ans': 'entrepreneur'},
    {'type': 'multiple_choice', 'q': 'Despite ___ tired, he kept working.', 'options': ['be', 'being', 'was', 'is'], 'ans': 'being'},
    {'type': 'listening', 'q': 'Nghe và gõ lại từ vựng chính xác:', 'audio_text': 'negotiate', 'ans': 'negotiate'},
    {'type': 'multiple_choice', 'q': 'Not only ___ the exam, but she also got the highest score.', 'options': ['she passed', 'did she pass', 'passed she', 'she did pass'], 'ans': 'did she pass'},
    {'type': 'listening', 'q': 'Nghe và gõ lại từ vựng chính xác:', 'audio_text': 'ubiquitous', 'ans': 'ubiquitous'},
    {'type': 'multiple_choice', 'q': 'It is imperative that he ___ immediately.', 'options': ['leaves', 'leave', 'left', 'leaving'], 'ans': 'leave'},
    {'type': 'listening', 'q': 'Nghe và gõ lại từ vựng chính xác:', 'audio_text': 'paradigm', 'ans': 'paradigm'},
  ];

  @override
  void initState() {
    super.initState();
    _initTts();
    _confettiController = ConfettiController(duration: const Duration(seconds: 3));
  }

  Future<void> _initTts() async {
    await flutterTts.setLanguage("en-US");
    await flutterTts.setSpeechRate(0.5);
  }

  Future<void> _speak(String text) async {
    if (text.isNotEmpty) await flutterTts.speak(text);
  }

  @override
  void dispose() {
    flutterTts.stop();
    _textController.dispose();
    _confettiController.dispose();
    super.dispose();
  }

  void _handleAnswer(String selectedOption) {
    if (selectedOption.toLowerCase().trim() == _questions[_currentIndex]['ans'].toString().toLowerCase().trim()) {
      _score++;
    }
    _textController.clear();
    if (_currentIndex < _questions.length - 1) {
      setState(() => _currentIndex++);
    } else {
      _calculateLevelAndFinish();
    }
  }

  Future<void> _calculateLevelAndFinish() async {
    if (_score <= 4) _calculatedLevel = "A1";
    else if (_score <= 8) _calculatedLevel = "A2";
    else if (_score <= 12) _calculatedLevel = "B1";
    else if (_score <= 16) _calculatedLevel = "B2";
    else if (_score <= 19) _calculatedLevel = "C1";
    else _calculatedLevel = "C2";

    setState(() => _isFinished = true);
    _confettiController.play();

    if (currentUser != null) {
      await _firestoreService.updateUserProfile(currentUser!.uid, {
        'current_cefr_level': _calculatedLevel,
        'has_done_placement_test': true,
      });
    }
  }

  void _goToDashboard() {
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const DashboardScreen()),
          (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isFinished) return _buildResultScreen();

    final currentQ = _questions[_currentIndex];
    bool isListening = currentQ['type'] == 'listening';
    final screenSize = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      appBar: AppBar(
        title: const Text('KIỂM TRA ĐẦU VÀO', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        backgroundColor: const Color(0xFF151515),
        automaticallyImplyLeading: false,
        centerTitle: true,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: LinearProgressIndicator(
            value: (_currentIndex + 1) / _questions.length,
            backgroundColor: Colors.white10,
            valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF00B0FF)),
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView( // Chống tràn màn hình khi hiện bàn phím
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 32.0),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 800), // Giới hạn độ rộng tối đa cho Web/Tablet
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Câu ${_currentIndex + 1} / ${_questions.length}',
                    style: const TextStyle(color: Color(0xFF00B0FF), fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const SizedBox(height: 24),

                  // Khung câu hỏi
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(screenSize.width > 600 ? 48 : 24),
                    decoration: BoxDecoration(
                      color: const Color(0xFF151515),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: Colors.white10),
                    ),
                    child: Column(
                      children: [
                        if (isListening) ...[
                          IconButton(
                            iconSize: 64,
                            color: const Color(0xFF00E676),
                            icon: const Icon(Icons.volume_up_rounded),
                            onPressed: () => _speak(currentQ['audio_text']),
                          ),
                          const SizedBox(height: 16),
                        ],
                        Text(
                          currentQ['q'] ?? '',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: screenSize.width > 600 ? 24 : 20,
                            color: Colors.white,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 40),

                  // Khu vực trả lời
                  if (isListening)
                    TextField(
                      controller: _textController,
                      onSubmitted: _handleAnswer,
                      style: const TextStyle(color: Colors.white, fontSize: 18),
                      textAlign: TextAlign.center,
                      decoration: InputDecoration(
                        hintText: 'Nhập từ bạn nghe được...',
                        hintStyle: const TextStyle(color: Colors.white38),
                        fillColor: const Color(0xFF1E1E1E),
                        filled: true,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                        contentPadding: const EdgeInsets.symmetric(vertical: 20),
                      ),
                    )
                  else
                    LayoutBuilder(
                      builder: (context, constraints) {
                        // Nếu màn hình hẹp, xếp 1 cột, nếu rộng xếp 2 cột
                        double itemWidth = constraints.maxWidth > 600
                            ? (constraints.maxWidth - 16) / 2
                            : constraints.maxWidth;

                        return Wrap(
                          spacing: 16,
                          runSpacing: 16,
                          children: (currentQ['options'] as List<String>).map((opt) {
                            return SizedBox(
                              width: itemWidth,
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF1E1E1E),
                                  padding: const EdgeInsets.symmetric(vertical: 24),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                    side: const BorderSide(color: Colors.white10),
                                  ),
                                  elevation: 0,
                                ),
                                onPressed: () => _handleAnswer(opt),
                                child: Text(
                                  opt,
                                  style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w500),
                                ),
                              ),
                            );
                          }).toList(),
                        );
                      },
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildResultScreen() {
    final screenSize = MediaQuery.of(context).size;
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: Stack(
        alignment: Alignment.center,
        children: [
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(32.0),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.stars_rounded, color: Color(0xFFFF9100), size: 120),
                      const SizedBox(height: 24),
                      const Text("HOÀN TẤT!", style: TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 16),
                      Text("Bạn trả lời đúng $_score/20 câu.", style: const TextStyle(color: Colors.white, fontSize: 20)),
                      const SizedBox(height: 12),
                      const Text(
                        "Dựa trên kết quả bài test, trình độ hiện tại của bạn là:",
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white70, fontSize: 16),
                      ),
                      const SizedBox(height: 32),
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 60),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFF9100).withOpacity(0.15),
                          borderRadius: BorderRadius.circular(32),
                          border: Border.all(color: const Color(0xFFFF9100), width: 2),
                          boxShadow: [
                            BoxShadow(color: const Color(0xFFFF9100).withOpacity(0.1), blurRadius: 20),
                          ],
                        ),
                        child: Text(
                          _calculatedLevel,
                          style: const TextStyle(color: Color(0xFFFF9100), fontSize: 64, fontWeight: FontWeight.bold),
                        ),
                      ),
                      const SizedBox(height: 48),
                      const Text(
                        "Hệ thống đã thiết lập sẵn Lộ trình học tập phù hợp dành riêng cho bạn.",
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white54, fontSize: 14),
                      ),
                      const SizedBox(height: 40),
                      SizedBox(
                        width: double.infinity,
                        child: NeonButton(text: "BẮT ĐẦU HỌC NGAY", onPressed: _goToDashboard),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.topCenter,
            child: ConfettiWidget(
              confettiController: _confettiController,
              blastDirection: pi / 2,
              maxBlastForce: 5,
              minBlastForce: 2,
              emissionFrequency: 0.05,
              numberOfParticles: 50,
              gravity: 0.1,
              colors: const [Colors.green, Colors.blue, Colors.pink, Colors.orange, Colors.purple],
            ),
          ),
        ],
      ),
    );
  }
}