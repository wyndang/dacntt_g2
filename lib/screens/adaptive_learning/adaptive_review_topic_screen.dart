import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'flashcard_screen.dart';
import '../../widgets/neon_button.dart';
import '../../widgets/neon_toast.dart';

class AdaptiveReviewTopicScreen extends StatelessWidget {
  const AdaptiveReviewTopicScreen({super.key});

  // HÀM KIỂM TRA DỮ LIỆU TRƯỚC KHI CHUYỂN TRANG
  Future<void> _checkAndNavigate(BuildContext context, String reviewType) async {
    // 1. Hiện vòng xoay loading mờ trên màn hình hiện tại
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator(color: Color(0xFF00B0FF))),
    );

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      Navigator.pop(context);
      return;
    }

    try {
      final url = Uri.parse('http://127.0.0.1:8000/word/adaptive-review/${user.uid}?type=$reviewType');
      final response = await http.get(url).timeout(const Duration(seconds: 8));

      // 2. Đóng vòng xoay loading
      if (context.mounted) Navigator.pop(context);

      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        final words = List<Map<String, dynamic>>.from(data['words']);

        // 3. NẾU KHÔNG CÓ TỪ NÀO -> HIỆN POPUP CHÚC MỪNG VÀ ĐỨNG YÊN
        if (words.isEmpty) {
          if (context.mounted) _showEmptyDialog(context);
        }
        // 4. NẾU CÓ TỪ -> CHUYỂN TRANG VÀ TRUYỀN DỮ LIỆU SANG
        else {
          if (context.mounted) {
            Navigator.push(context, MaterialPageRoute(builder: (_) => FlashcardScreen(reviewType: reviewType, initialWords: words)));
          }
        }
      }
    } catch (e) {
      if (context.mounted) Navigator.pop(context);

      // Fallback offline
      final fallbackWords = [
        {'id': 'fallback1', 'word': 'Persistent', 'pronunciation': '/pərˈsɪstənt/', 'meaning': 'Kiên trì, bền bỉ', 'ai_example': 'He was persistent in his studies.'},
        {'id': 'fallback2', 'word': 'Resilient', 'pronunciation': '/rɪˈzɪliənt/', 'meaning': 'Kiên cường', 'ai_example': 'She is a resilient girl.'}
      ];
      if (context.mounted) {
        showNeonToast(context, 'Loading local fallback data...', isSuccess: false);
        Navigator.push(context, MaterialPageRoute(builder: (_) => FlashcardScreen(reviewType: reviewType, initialWords: fallbackWords)));
      }
    }
  }

  void _showEmptyDialog(BuildContext context) {
    showDialog(
        context: context,
        builder: (context) {
          return AlertDialog(
            backgroundColor: const Color(0xFF151515),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: Color(0xFF00E676), width: 2)),
            title: const Text('AWESOME!', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF00E676), fontWeight: FontWeight.bold, letterSpacing: 1.5)),
            content: const Text(
              'You have no words left to review for this category today. Great job!',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70, fontSize: 16, height: 1.5),
            ),
            actionsAlignment: MainAxisAlignment.center,
            actions: [
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF00E676), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                onPressed: () => Navigator.pop(context),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 24.0, vertical: 12.0),
                  child: Text('OK', style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          );
        }
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text('SMART REVIEW', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.5)),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.all(24.0),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight - 48),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Icon(Icons.psychology, size: 80, color: Color(0xFF00B0FF)),
                    const SizedBox(height: 24),
                    const Text(
                      'Adaptive Learning System',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Choose a personalized review source tailored to your memory curve:',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white70, fontSize: 16, height: 1.5),
                    ),
                    const SizedBox(height: 48),
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 400),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            NeonButton(
                              text: 'REVIEW HARD WORDS (SM-2)',
                              onPressed: () => _checkAndNavigate(context, 'sm2'),
                            ),
                            const SizedBox(height: 24),
                            NeonButton(
                              text: 'REVIEW MISTAKES FROM QUIZ',
                              onPressed: () => _checkAndNavigate(context, 'mistakes'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}