import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import '../screens/profile/top_up_screen.dart';
import '../screens/dashboard/dashboard_screen.dart';
import '../screens/flashcards/deck_list_screen.dart';
import '../screens/flashcards/my_flashcard_topic_screen.dart';
import '../screens/leaderboard/leaderboard_screen.dart';
import '../screens/profile/profile_screen.dart';
import '../screens/chatbot/chatbot_screen.dart';
import '../screens/auth/login_screen.dart';
import '../screens/quiz/ai_quiz_topic_screen.dart';
import '../screens/syllabus/syllabus_screen.dart';
import '../screens/adaptive_learning/reading_topic_screen.dart';
import '../../services/firestore_service.dart';
import '../../widgets/neon_toast.dart';
import '../screens/adaptive_learning/flashcard_screen.dart';

class AppDrawer extends StatefulWidget {
  const AppDrawer({super.key});

  @override
  State<AppDrawer> createState() => _AppDrawerState();
}

class _AppDrawerState extends State<AppDrawer> {
  int _reviewCount = 0;
  bool _isLoadingMenu = true;

  @override
  void initState() {
    super.initState();
    _checkPendingReviews();
  }

  // Hàm kiểm tra tổng số lượng từ cần ôn
  Future<void> _checkPendingReviews() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      int count = await FirestoreService().getPendingReviewCount(uid);
      if (mounted) {
        setState(() {
          _reviewCount = count;
          _isLoadingMenu = false;
        });
      }
    } else {
      if (mounted) setState(() => _isLoadingMenu = false);
    }
  }

  // Hàm xử lý khi bấm vào Nút Smart Review
  Future<void> _handleReviewClick() async {
    // Hiện loading
    showDialog(context: context, barrierDismissible: false, builder: (_) => const Center(child: CircularProgressIndicator(color: Color(0xFF00E676))));

    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    try {
      // Gọi API trộn ngẫu nhiên tối đa 5 từ
      final url = Uri.parse('http://127.0.0.1:8000/word/adaptive-review/$uid');
      final response = await http.get(url).timeout(const Duration(seconds: 8));

      if (mounted) Navigator.pop(context); // Tắt loading vòng xoay

      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        final words = List<Map<String, dynamic>>.from(data['words']);

        if (words.isEmpty) {
          if (mounted) showNeonToast(context, 'No words pending right now!', isSuccess: true);
        } else {
          if (mounted) {
            Navigator.pop(context); // Tự động đóng Drawer trước khi chuyển trang
            Navigator.push(context, MaterialPageRoute(builder: (_) => FlashcardScreen(reviewType: 'smart_review', initialWords: words))).then((_) => _checkPendingReviews());          }
        }
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        showNeonToast(context, 'Network error. Please try again.', isSuccess: false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Logic khóa menu nếu số lượng từ = 0
    bool isLocked = _reviewCount == 0;

    return Drawer(
      backgroundColor: const Color(0xFF151515),
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          DrawerHeader(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFFFF007F), Color(0xFFD500F9)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: const [
                Icon(Icons.auto_awesome, color: Colors.white, size: 40),
                SizedBox(height: 12),
                Text(
                  'ADAPTIVE ENGLISH',
                  style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),

          // SỬ DỤNG TẤT CẢ PUSH REPLACEMENT THAY VÌ PUSH
          _buildDrawerItem(context, Icons.dashboard, 'Dashboard', () {
            Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const DashboardScreen()));
          }),

          _buildDrawerItem(context, Icons.map_outlined, 'Learning Map', () {
            Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const SyllabusScreen()));
          }, color: const Color(0xFF00E676)),

          _buildDrawerItem(context, Icons.leaderboard, 'Leaderboard', () {
            Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const LeaderboardScreen()));
          }),

          const Divider(color: Colors.white24),

          // ==========================================
          // TÍNH NĂNG SMART REVIEW (NÚT ĐƠN ĐỘC CÓ BỘ ĐẾM SỐ)
          // ==========================================
          ListTile(
            leading: Icon(
                isLocked ? Icons.lock : Icons.psychology,
                color: isLocked ? Colors.white38 : const Color(0xFFFF2E2E)
            ),
            title: Row(
              children: [
                Text(
                    'Smart Review',
                    style: TextStyle(
                        color: isLocked ? Colors.white38 : const Color(0xFFFF2E2E),
                        fontSize: 16,
                        fontWeight: FontWeight.w500
                    )
                ),
                const SizedBox(width: 8),
                // Hiển thị Khung số đếm và bóng đèn nếu có từ cần ôn
                if (!isLocked && !_isLoadingMenu)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.amber.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.amber),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.lightbulb, color: Colors.amber, size: 14),
                        const SizedBox(width: 4),
                        Text('$_reviewCount', style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.bold, fontSize: 13)),
                      ],
                    ),
                  ),
              ],
            ),
            onTap: () {
              if (isLocked) {
                showNeonToast(context, 'Everything is caught up! Great job.', isSuccess: true);
              } else {
                _handleReviewClick();
              }
            },
          ),

          _buildDrawerItem(context, Icons.collections_bookmark, 'My Flashcards', () {
            Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const MyFlashcardTopicScreen()));
          }),

          _buildDrawerItem(context, Icons.view_carousel, 'Flashcard Decks', () {
            Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const DeckListScreen()));
          }, color: Colors.amber),
          _buildDrawerItem(context, Icons.menu_book, 'Reading', () {
            Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const ReadingTopicScreen()));
          }, color: const Color(0xFFFF9100)),
          _buildDrawerItem(context, Icons.quiz, 'AI Mixed Quiz', () {
            Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const AiQuizTopicScreen()));
          }, color: const Color(0xFF00B0FF)),

          _buildDrawerItem(context, Icons.smart_toy, 'AI Tutor', () {
            Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const ChatbotScreen()));
          }, color: const Color(0xFFD500F9)),

          const Divider(color: Colors.white24),

          _buildDrawerItem(context, Icons.person, 'My Profile', () {
            Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const ProfileScreen()));
          }),
          ListTile(
            leading: const Icon(Icons.shopping_cart, color: Colors.white70),
            title: const Text('Shop & VIP', style: TextStyle(color: Colors.white70)),
            onTap: () {
              Navigator.pop(context); // Đóng drawer
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const TopUpScreen()),
              );
            },
          ),
          _buildDrawerItem(context, Icons.logout, 'Logout', () async {
            await FirebaseAuth.instance.signOut();
            if (context.mounted) {
              Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const LoginScreen()), (route) => false);
            }
          }, color: const Color(0xFFFF007F)),
        ],
      ),
    );
  }

  Widget _buildDrawerItem(BuildContext context, IconData icon, String title, VoidCallback onTap, {Color color = Colors.white70}) {
    return ListTile(
      leading: Icon(icon, color: color),
      title: Text(title, style: TextStyle(color: color, fontSize: 16, fontWeight: FontWeight.w500)),
      onTap: () {
        Navigator.pop(context); // Đóng menu trước
        onTap(); // Chạy hàm callback (trong đó chứa pushReplacement)
      },
    );
  }
}