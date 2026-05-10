import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flip_card/flip_card.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import '../../services/firestore_service.dart';
import '../../widgets/neon_toast.dart';
import '../dashboard/dashboard_screen.dart';

class FlashcardScreen extends StatefulWidget {
  final bool isPopup;
  final String reviewType;
  final List<Map<String, dynamic>> initialWords;

  const FlashcardScreen({
    super.key,
    this.isPopup = false,
    this.reviewType = 'sm2', // 'sm2', 'mistakes', 'smart_review', hoặc 'custom_deck'
    this.initialWords = const [],
  });

  @override
  State<FlashcardScreen> createState() => _FlashcardScreenState();
}

class _FlashcardScreenState extends State<FlashcardScreen> {
  late List<Map<String, dynamic>> _adaptiveVocabulary;
  int _currentIndex = 0;

  GlobalKey<FlipCardState> cardKey = GlobalKey<FlipCardState>();
  final FlutterTts flutterTts = FlutterTts();

  @override
  void initState() {
    super.initState();
    _adaptiveVocabulary = List.from(widget.initialWords);
    _initTts();
  }

  Future<void> _initTts() async {
    await flutterTts.setLanguage("en-US");
    await flutterTts.setSpeechRate(0.5);
  }

  Future<void> _speak(String text) async {
    await flutterTts.speak(text);
  }

  @override
  void dispose() {
    flutterTts.stop();
    super.dispose();
  }

  void _showCompletionDialog() {
    showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) {
          return AlertDialog(
            backgroundColor: const Color(0xFF151515),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: Color(0xFF00B0FF), width: 2)),
            title: const Text('EXCELLENT!', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF00B0FF), fontWeight: FontWeight.bold, letterSpacing: 1.5)),
            content: const Text(
              'You have successfully reviewed all the words in this session. Keep up the good work!',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70, fontSize: 16, height: 1.5),
            ),
            actionsAlignment: MainAxisAlignment.center,
            actions: [
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF00B0FF),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () {
                  Future.microtask(() {
                    if (mounted) {
                      Navigator.pop(context); // Đóng Dialog
                      Navigator.pop(context); // Quay lại màn hình Menu
                    }
                  });
                },
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                  child: Text('BACK TO MENU', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          );
        }
    );
  }

  // HÀM XỬ LÝ LƯỚT THẺ BÌNH THƯỜNG (CHO CUSTOM DECK - KHÔNG GỌI API)
  Future<void> _handleNextCard() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      FirestoreService().incrementDailyWordsLearned(user.uid); // Vẫn cộng điểm Quest học từ
    }

    if (!cardKey.currentState!.isFront) {
      cardKey.currentState!.toggleCard();
    }

    Future.delayed(const Duration(milliseconds: 200), () {
      if (mounted) {
        setState(() {
          if (_currentIndex < _adaptiveVocabulary.length - 1) {
            _currentIndex++;
          } else {
            _showCompletionDialog();
          }
        });
      }
    });
  }

  // HÀM XỬ LÝ SM-2 (CHO SMART REVIEW - CÓ GỌI API)
  Future<void> _handleReview(int quality) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || _adaptiveVocabulary.isEmpty) return;

    final wordId = _adaptiveVocabulary[_currentIndex]['id'];

    if (!cardKey.currentState!.isFront) {
      cardKey.currentState!.toggleCard();
    }

    FirestoreService().incrementDailyWordsLearned(user.uid); // Cộng điểm Quest học từ

    Future.delayed(const Duration(milliseconds: 200), () {
      if (mounted) {
        setState(() {
          if (_currentIndex < _adaptiveVocabulary.length - 1) {
            _currentIndex++;
          } else {
            _showCompletionDialog();
          }
        });
      }
    });

    try {
      await http.post(
        Uri.parse('http://127.0.0.1:8000/word/review'),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({"user_id": user.uid, "word_id": wordId, "quality": quality}),
      );
    } catch (e) {
      print("Offline mode: Data will be synced later.");
    }
  }

  void _safeClose() {
    Future.microtask(() {
      if (!mounted) return;
      if (widget.isPopup) {
        Navigator.of(context, rootNavigator: true).pop();
      } else {
        if (Navigator.canPop(context)) {
          Navigator.pop(context);
        } else {
          Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const DashboardScreen()));
        }
      }
    });
  }

  void _saveToMyFlashcards(Map<String, dynamic> wordData) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final topics = ['Emotions & States', 'Appearance & Personality', 'Daily Life', 'Work & Study', 'Tech & Science', 'Arts & Entertainment', 'Idioms'];
    String selectedTopic = topics.first;

    showDialog(
        context: context,
        builder: (context) {
          return StatefulBuilder(
              builder: (context, setStateDialog) {
                return AlertDialog(
                  backgroundColor: const Color(0xFF151515),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: Color(0xFFD500F9))),
                  title: const Text('SAVE TO MY FLASHCARDS', style: TextStyle(color: Colors.white, fontSize: 16)),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Word: ${wordData['word']}', style: const TextStyle(color: Color(0xFFD500F9), fontWeight: FontWeight.bold, fontSize: 18)),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<String>(
                        dropdownColor: const Color(0xFF1E1E1E),
                        value: selectedTopic,
                        style: const TextStyle(color: Colors.white),
                        items: topics.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                        onChanged: (val) => setStateDialog(() => selectedTopic = val!),
                      ),
                    ],
                  ),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(context), child: const Text('CANCEL', style: TextStyle(color: Colors.white54))),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFD500F9)),
                      onPressed: () async {
                        await FirestoreService().addMyFlashcard(uid, {
                          'word': wordData['word'],
                          'pronunciation': wordData['pronunciation'] ?? '',
                          'translation': wordData['translation'] ?? wordData['meaning'] ?? '',
                          'topic': selectedTopic,
                        });
                        if (mounted) {
                          Navigator.pop(context);
                          showNeonToast(context, 'Saved!', isSuccess: true);
                        }
                      },
                      child: const Text('SAVE', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                    ),
                  ],
                );
              }
          );
        }
    );
  }

  @override
  Widget build(BuildContext context) {
    // Tên tiêu đề AppBar theo ngữ cảnh
    String appBarTitle = 'FLASHCARD DECK';
    if (widget.reviewType == 'sm2') appBarTitle = 'SM-2 REVIEW';
    if (widget.reviewType == 'mistakes') appBarTitle = 'QUIZ MISTAKES';
    if (widget.reviewType == 'smart_review') appBarTitle = 'SMART REVIEW';

    // Đề phòng trường hợp lỗi mạng lọt được vào đây
    if (_adaptiveVocabulary.isEmpty) {
      return Scaffold(
        backgroundColor: const Color(0xFF0A0A0A),
        appBar: AppBar(
          automaticallyImplyLeading: !widget.isPopup,
          title: Text(appBarTitle, style: const TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.5)),
          actions: [
            IconButton(icon: const Icon(Icons.close, color: Colors.white54, size: 28), onPressed: _safeClose),
          ],
        ),
        body: const Center(child: Text('Awesome!\nYou have no words left to review.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontSize: 20))),
      );
    }

    final currentWordData = _adaptiveVocabulary[_currentIndex];

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      appBar: AppBar(
        automaticallyImplyLeading: !widget.isPopup,
        title: Text(appBarTitle, style: const TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.5)),
        actions: [
          IconButton(icon: const Icon(Icons.close, color: Colors.white54, size: 28), onPressed: _safeClose),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 12.0),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight - 24,
                      maxWidth: 700,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Card ${_currentIndex + 1} of ${_adaptiveVocabulary.length}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white54, fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 20),

                        // Bọc FlipCard để đảm bảo nó luôn hiển thị chuẩn
                        Container(
                          constraints: const BoxConstraints(minHeight: 400),
                          child: FlipCard(
                            key: cardKey,
                            direction: FlipDirection.HORIZONTAL,
                            front: _buildFrontCard(currentWordData),
                            back: _buildBackCard(currentWordData),
                          ),
                        ),

                        const SizedBox(height: 30),

                        // Lời nhắc động theo chế độ học
                        Text(
                            widget.reviewType == 'custom_deck' ? 'Flip the card to see details' : 'How well did you remember this?',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white70)
                        ),
                        const SizedBox(height: 16),

                        _buildRatingSection(constraints.maxWidth),

                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                );
              }
          ),
        ),
      ),
    );
  }

  Widget _buildRatingSection(double maxWidth) {
    // NẾU LÀ CUSTOM DECK -> CHỈ HIỆN 1 NÚT NEXT CARD
    if (widget.reviewType == 'custom_deck') {
      return Row(
        children: [
          Expanded(
            child: _buildRatingButton('NEXT CARD ➔', const Color(0xFF00B0FF), _handleNextCard),
          ),
        ],
      );
    }

    // NẾU LÀ SMART REVIEW (SM-2) -> HIỆN 4 NÚT ĐÁNH GIÁ KHÓ DỄ
    if (maxWidth > 500) {
      return Row(
        children: [
          Expanded(child: _buildRatingButton('AGAIN', const Color(0xFFFF1744), () => _handleReview(1))),
          const SizedBox(width: 12),
          Expanded(child: _buildRatingButton('HARD', const Color(0xFFFF9100), () => _handleReview(2))),
          const SizedBox(width: 12),
          Expanded(child: _buildRatingButton('GOOD', const Color(0xFF00E676), () => _handleReview(4))),
          const SizedBox(width: 12),
          Expanded(child: _buildRatingButton('EASY', const Color(0xFF00B0FF), () => _handleReview(5))),
        ],
      );
    } else {
      return Column(
        children: [
          Row(
            children: [
              Expanded(child: _buildRatingButton('AGAIN', const Color(0xFFFF1744), () => _handleReview(1))),
              const SizedBox(width: 12),
              Expanded(child: _buildRatingButton('HARD', const Color(0xFFFF9100), () => _handleReview(2))),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _buildRatingButton('GOOD', const Color(0xFF00E676), () => _handleReview(4))),
              const SizedBox(width: 12),
              Expanded(child: _buildRatingButton('EASY', const Color(0xFF00B0FF), () => _handleReview(5))),
            ],
          ),
        ],
      );
    }
  }

  Widget _buildRatingButton(String label, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.5), width: 1.5),
        ),
        child: Text(label, textAlign: TextAlign.center, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 14)),
      ),
    );
  }

  Widget _buildFrontCard(Map<String, dynamic> wordData) {
    return Container(
      constraints: const BoxConstraints(minHeight: 400),
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF151515),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFFF007F).withOpacity(0.5), width: 2),
      ),
      child: Stack(
        alignment: Alignment.center, // Ép nội dung ở giữa thẻ
        children: [
          // Nội dung chính
          Container(
            constraints: const BoxConstraints(minHeight: 400),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Column(
              mainAxisSize: MainAxisSize.min, // Giữ chữ gom lại tại tâm
              children: [
                const Text('TAP TO FLIP', style: TextStyle(color: Colors.white38, letterSpacing: 2, fontSize: 12)),
                const SizedBox(height: 24),
                // Chữ To Rõ Ràng
                Text(wordData['word'], textAlign: TextAlign.center, style: const TextStyle(fontSize: 48, fontWeight: FontWeight.w900, color: Colors.white)),
              ],
            ),
          ),
          // Nút Icon loa nổi lên góc trên
          Positioned(
            top: 16,
            right: 16,
            child: IconButton(
              icon: const Icon(Icons.volume_up, color: Color(0xFFFF007F), size: 32),
              onPressed: () => _speak(wordData['word']),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBackCard(Map<String, dynamic> wordData) {
    String translation = wordData['translation'] ?? wordData['meaning'] ?? 'N/A';
    String pronunciation = wordData['pronunciation'] ?? '';

    return Container(
      constraints: const BoxConstraints(minHeight: 400),
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF151515),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFD500F9).withOpacity(0.5), width: 2),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            constraints: const BoxConstraints(minHeight: 400),
            alignment: Alignment.center,
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Text(wordData['word'], textAlign: TextAlign.center, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.white)),
                    ),
                    IconButton(
                      icon: const Icon(Icons.volume_up, color: Color(0xFF00E676)),
                      onPressed: () => _speak(wordData['word']),
                    )
                  ],
                ),
                const SizedBox(height: 4),
                if (pronunciation.isNotEmpty)
                  Text(pronunciation, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, color: Colors.white54, fontStyle: FontStyle.italic)),
                const SizedBox(height: 20),
                Text(translation, textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, color: Color(0xFF00E676), fontWeight: FontWeight.w500)),

                if (wordData['ai_example'] != null && wordData['ai_example'].toString().isNotEmpty) ...[
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFD500F9).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFD500F9).withOpacity(0.3)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('AI EXAMPLE', style: TextStyle(color: Color(0xFFD500F9), fontSize: 12, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        Text(wordData['ai_example'], style: const TextStyle(color: Colors.white, fontSize: 15, height: 1.4)),
                      ],
                    ),
                  ),
                ]
              ],
            ),
          ),
          Positioned(
            top: 14,
            right: 14,
            child: IconButton(
              icon: const Icon(Icons.bookmark_add, color: Color(0xFFD500F9), size: 32),
              tooltip: 'Save to My Flashcards',
              onPressed: () => _saveToMyFlashcards(wordData),
            ),
          ),
        ],
      ),
    );
  }
}