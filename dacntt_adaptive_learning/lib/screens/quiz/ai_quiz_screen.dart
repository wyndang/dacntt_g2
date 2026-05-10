import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_tts/flutter_tts.dart';
import '../../services/firestore_service.dart';
import '../../widgets/neon_button.dart';
import '../../widgets/neon_toast.dart';
import '../dashboard/dashboard_screen.dart';
import 'ai_quiz_review_screen.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../../services/local_db_service.dart';

class AiQuizScreen extends StatefulWidget {
  final String topic;

  const AiQuizScreen({super.key, required this.topic});

  @override
  State<AiQuizScreen> createState() => _AiQuizScreenState();
}

class _AiQuizScreenState extends State<AiQuizScreen> with SingleTickerProviderStateMixin {
  bool _isGenerating = true;
  List<Map<String, dynamic>> _questions = [];
  int _currentIndex = 0;

  int _score = 0;
  int _correctAnswers = 0;
  int _timeLeft = 120;
  final int _totalTime = 120;
  Timer? _timer;

  // Xử lý Form và Audio
  final TextEditingController _answerController = TextEditingController();
  final FlutterTts flutterTts = FlutterTts();
  List<Map<String, dynamic>> _reviewHistory = [];

  // Animation cho câu hỏi
  late AnimationController _animationController;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _initAnimations();
    _initTts();

    // FIX LỖI VÒNG ĐỜI CONTEXT: Chỉ gọi AI sau khi màn hình đã vẽ xong (build xong)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _generateQuizFromAI();
    });
  }

  void _initAnimations() {
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(1.0, 0.0),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOutCubic,
    ));
    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeIn,
    ));
  }

  Future<void> _initTts() async {
    await flutterTts.setLanguage("en-US");
    await flutterTts.setSpeechRate(0.5);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _answerController.dispose();
    flutterTts.stop();
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _generateQuizFromAI() async {
    final user = FirebaseAuth.instance.currentUser;
    final userId = user?.uid ?? "anonymous_user";

    try {
      final url = Uri.parse('http://127.0.0.1:8000/quiz/generate');

      final response = await http.post(
        url,
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({"uid": userId, "topic": widget.topic, "cefr_level": "A2"}),
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final responseData = jsonDecode(utf8.decode(response.bodyBytes));

        // =========================================================
        // FIX LỖI TYPE ERROR TẠI ĐÂY: Xử lý linh hoạt cả List và Map
        // =========================================================
        List<Map<String, dynamic>> parsedQuiz;
        if (responseData is List) {
          // Trường hợp Backend trả thẳng về một Array [...]
          parsedQuiz = List<Map<String, dynamic>>.from(responseData);
        } else if (responseData is Map && responseData.containsKey('quiz')) {
          // Trường hợp Backend trả về Object {"quiz": [...]}
          parsedQuiz = List<Map<String, dynamic>>.from(responseData['quiz']);
        } else {
          throw Exception("Invalid data format from server");
        }

        // ===============================================================
        // BƯỚC ĂN ĐIỂM: LƯU BỘ ĐỀ VÀO LOCAL DATABASE (Ổ CỨNG) KHI CÓ MẠNG
        // ===============================================================
        await LocalDbService().saveFallbackQuiz(parsedQuiz);

        _loadDataToUI(parsedQuiz);
      } else {
        throw Exception("Server Error: ${response.statusCode}");
      }
    } catch (e) {
      print("Network/AI issue. Activating Fallback... Error: $e");

      final fallbackQuiz = [
        {
          "type": "multiple_choice",
          "question": "The neon lights of the cyberpunk city are extremely ___ at night, making it hard to sleep.",
          "options": ["bright", "brightly", "brightness", "brighten"],
          "answer": "bright"
        },
        {
          "type": "fill_blank",
          "question": "He was very ___ in his effort to learn English. He studied every single day without giving up. (Hint: starts with 'p')",
          "answer": "persistent"
        },
        {
          "type": "listening",
          "question": "Listen to the audio and type the exact word you hear.",
          "audio_text": "hypnotic",
          "answer": "hypnotic"
        },
      ];

      if (mounted) {
        showNeonToast(context, 'Connection timeout. Loading Offline Fallback Quiz!', isSuccess: false);
      }

      // ===============================================================
      // KHI MẤT MẠNG: LÔI DỮ LIỆU TỪ Ổ CỨNG RA XÀI THAY VÌ BÁO LỖI
      // ===============================================================
      final offlineQuiz = await LocalDbService().getFallbackQuiz();
      if (offlineQuiz.isNotEmpty) {
        _loadDataToUI(offlineQuiz);
      } else {
        _loadDataToUI(fallbackQuiz); // Fallback cứng nếu LocalDB trống
      }
    }
  }

  void _loadDataToUI(List<Map<String, dynamic>> data) {
    if (mounted) {
      setState(() {
        _questions = data;
        _isGenerating = false;
      });
      _startTimer();
      _animationController.forward();
    }
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_timeLeft > 0) {
        setState(() => _timeLeft--);
      } else {
        _timer?.cancel();
        _finishQuiz(timeOut: true);
      }
    });
  }

  void _handleAnswer(String selectedOption) {
    if (selectedOption.trim().isEmpty) return;

    final currentQ = _questions[_currentIndex];
    final isCorrect = selectedOption.toLowerCase().trim() == currentQ['answer'].toString().toLowerCase().trim();

    _reviewHistory.add({
      'question': currentQ['question'],
      'type': currentQ['type'],
      'correct_answer': currentQ['answer'],
      'user_answer': selectedOption,
      'is_correct': isCorrect,
    });

    if (isCorrect) {
      setState(() {
        _correctAnswers++;
        _score += 100 + (_timeLeft * 2);
      });
      showNeonToast(context, 'Correct! +${100 + (_timeLeft * 2)}', isSuccess: true);
    } else {
      showNeonToast(context, 'Wrong answer!', isSuccess: false);

      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        FirestoreService().saveQuizMistake(user.uid, currentQ);
      }
    }

    _answerController.clear();

    _animationController.reverse().then((_) {
      if (!mounted) return;
      if (_currentIndex < _questions.length - 1) {
        setState(() => _currentIndex++);
        _animationController.forward();
      } else {
        _timer?.cancel();
        _finishQuiz(timeOut: false);
      }
    });
  }

  Future<void> _finishQuiz({required bool timeOut}) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      int timeTaken = _totalTime - _timeLeft;
      await FirestoreService().saveQuizResult(
          user.uid,
          _score,
          timeTaken,
          _correctAnswers,
          _questions.length,
          _reviewHistory
      );

      // GỌI HÀM CẤP HUY HIỆU (Nếu trả lời đúng 100% thì truyền isPerfectQuiz = true)
      await FirestoreService().checkAndUnlockBadges(
          user.uid,
          isPerfectQuiz: _correctAnswers == _questions.length
      );

      // Gọi cập nhật chuỗi học (streak)
      await FirestoreService().updateLearningStreak(user.uid);
    }

    if (!mounted) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF151515),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: const BorderSide(color: Color(0xFF00B0FF), width: 2)),
          title: const Text('QUIZ COMPLETED', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF00B0FF), fontWeight: FontWeight.bold, letterSpacing: 2)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (timeOut) const Text('⏰ Time is up!', style: TextStyle(color: Color(0xFFFF1744), fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              const Text('Your Score:', style: TextStyle(color: Colors.white70)),
              Text('$_score', style: const TextStyle(fontSize: 48, fontWeight: FontWeight.w900, color: Colors.white)),
              const SizedBox(height: 16),
              Text('Correct Answers: $_correctAnswers / ${_questions.length}', style: const TextStyle(color: Colors.white54)),
            ],
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            TextButton(
              onPressed: () => Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const DashboardScreen()), (route) => false),
              child: const Text('DASHBOARD', style: TextStyle(color: Colors.white54)),
            ),
            const SizedBox(width: 8),
            NeonButton(
              text: 'REVIEW ANSWERS',
              onPressed: () {
                Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => AiQuizReviewScreen(reviewData: _reviewHistory)));
              },
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isGenerating) return _buildLoadingScreen();

    final question = _questions[_currentIndex];
    final String type = question['type'];

    return Scaffold(
      appBar: AppBar(
        title: Text('QUIZ: ${widget.topic.toUpperCase()}', style: const TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1, fontSize: 16)),
        actions: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            margin: const EdgeInsets.only(right: 16, top: 8, bottom: 8),
            decoration: BoxDecoration(
              color: _timeLeft < 10 ? const Color(0xFFFF1744).withOpacity(0.2) : const Color(0xFF00B0FF).withOpacity(0.2),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _timeLeft < 10 ? const Color(0xFFFF1744) : const Color(0xFF00B0FF)),
            ),
            child: Row(
              children: [
                Icon(Icons.timer, color: _timeLeft < 10 ? const Color(0xFFFF1744) : const Color(0xFF00B0FF), size: 18),
                const SizedBox(width: 8),
                Text('$_timeLeft s', style: TextStyle(color: _timeLeft < 10 ? const Color(0xFFFF1744) : const Color(0xFF00B0FF), fontWeight: FontWeight.bold)),
              ],
            ),
          )
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4.0),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            child: LinearProgressIndicator(
              value: (_currentIndex + 1) / _questions.length,
              backgroundColor: Colors.white10,
              valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF00B0FF)),
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: LayoutBuilder(
                builder: (context, constraints) {
                  return SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.all(24.0),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: constraints.maxHeight - 48),
                      child: FadeTransition(
                        opacity: _fadeAnimation,
                        child: SlideTransition(
                          position: _slideAnimation,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text('Question ${_currentIndex + 1} of ${_questions.length}', style: const TextStyle(color: Color(0xFF00B0FF), fontWeight: FontWeight.bold, fontSize: 16)),
                              const SizedBox(height: 24),

                              Container(
                                constraints: const BoxConstraints(minHeight: 150),
                                padding: const EdgeInsets.all(32),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF151515),
                                  borderRadius: BorderRadius.circular(24),
                                  border: Border.all(color: Colors.white10),
                                  boxShadow: [BoxShadow(color: const Color(0xFF00B0FF).withOpacity(0.05), blurRadius: 20, spreadRadius: 5)],
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    if (type == 'listening') ...[
                                      IconButton(
                                        icon: const Icon(Icons.volume_up, color: Color(0xFFD500F9), size: 64),
                                        onPressed: () => flutterTts.speak(question['audio_text']),
                                      ),
                                      const SizedBox(height: 16),
                                    ],
                                    Text(
                                      question['question'],
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(fontSize: 24, color: Colors.white, height: 1.5, fontWeight: FontWeight.w500),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 40),

                              type == 'multiple_choice'
                                  ? _buildMultipleChoiceUI(List<String>.from(question['options'] ?? []), constraints.maxWidth)
                                  : _buildFillBlankUI(),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMultipleChoiceUI(List<String> options, double parentMaxWidth) {
    return Wrap(
      spacing: 16,
      runSpacing: 16,
      alignment: WrapAlignment.center,
      children: options.map((option) {
        final double itemWidth = parentMaxWidth > 500
            ? (parentMaxWidth - 16) / 2
            : parentMaxWidth;

        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _handleAnswer(option),
            borderRadius: BorderRadius.circular(16),
            highlightColor: const Color(0xFF00B0FF).withOpacity(0.2),
            splashColor: const Color(0xFF00B0FF).withOpacity(0.3),
            child: Container(
              width: itemWidth,
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1E1E),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white24),
              ),
              child: Center(
                child: Text(
                    option,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildFillBlankUI() {
    return Column(
      children: [
        TextField(
          controller: _answerController,
          style: const TextStyle(color: Colors.white, fontSize: 20),
          textAlign: TextAlign.center,
          textInputAction: TextInputAction.done,
          onSubmitted: (val) => _handleAnswer(val),
          decoration: InputDecoration(
            hintText: 'Type your answer here...',
            hintStyle: const TextStyle(color: Colors.white38),
            filled: true,
            fillColor: const Color(0xFF1E1E1E),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
            contentPadding: const EdgeInsets.all(24),
          ),
        ),
        const SizedBox(height: 24),
        NeonButton(
          text: 'SUBMIT ANSWER',
          onPressed: () => _handleAnswer(_answerController.text),
        )
      ],
    );
  }

  Widget _buildLoadingScreen() {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.auto_awesome, color: Color(0xFF00B0FF), size: 60),
            const SizedBox(height: 24),
            const CircularProgressIndicator(color: Color(0xFF00B0FF)),
            const SizedBox(height: 24),
            const Text('AI is generating a multimodal quiz...', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }
}