import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../services/firestore_service.dart';
import '../../widgets/neon_button.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/neon_toast.dart';
import '../chatbot/chatbot_screen.dart';
import '../daily_review/daily_review_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  final User? currentUser = FirebaseAuth.instance.currentUser;

  bool _isLoading = true;
  String _fullName = "Learner";
  String _cefrLevel = "A1";
  int _streak = 0;
  int _wordsMastered = 0;
  double _accuracyRate = 0.0;
  int _dueReviewCount = 0;

  int _wordsLearnedToday = 0;
  int _quizzesTakenToday = 0;

  // TÁCH TRẠNG THÁI NHẬN QUÀ THÀNH 2 BIẾN RIÊNG BIỆT
  bool _isWordsRewardClaimed = false;
  bool _isQuizzesRewardClaimed = false;

  List<double> _accuracyHistory = [0, 0, 0, 0, 0, 0, 0];

  final int TARGET_WORDS = 20;
  final int TARGET_QUIZZES = 2;

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
  }

  Future<void> _loadDashboardData() async {
    if (currentUser == null) return;

    try {
      final doc = await _firestoreService.getUserProfile(currentUser!.uid);
      final reviewCount = await _firestoreService.getDueReviewCount(currentUser!.uid);

      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>;

        String rawName = data['full_name'] ?? 'Learner';
        List<String> nameParts = rawName.split(' ');
        String shortName = nameParts.isNotEmpty ? nameParts.last : rawName;

        String todayStr = DateTime.now().toIso8601String().split('T')[0];

        // --- XỬ LÝ DAILY QUESTS & REWARD ---
        Map<String, dynamic> quests = data['daily_quests'] ?? {};
        String lastQuestUpdate = quests['last_update'] ?? '';

        int tempWords = 0;
        int tempQuizzes = 0;
        bool tempWordsClaimed = false;
        bool tempQuizzesClaimed = false;

        if (lastQuestUpdate != todayStr) {
          // Sang ngày mới -> Reset nhiệm vụ và trạng thái nhận quà
          _firestoreService.updateUserProfile(currentUser!.uid, {
            'daily_quests': {
              'words_learned': 0,
              'quizzes_taken': 0,
              'words_reward_claimed': false,
              'quizzes_reward_claimed': false,
              'last_update': todayStr,
            }
          });
        } else {
          tempWords = quests['words_learned'] ?? 0;
          tempQuizzes = quests['quizzes_taken'] ?? 0;
          // Đọc trạng thái đã nhận thưởng (mặc định false nếu key chưa tồn tại)
          tempWordsClaimed = quests['words_reward_claimed'] ?? false;
          tempQuizzesClaimed = quests['quizzes_reward_claimed'] ?? false;
        }

        // --- XỬ LÝ LỊCH SỬ ACCURACY ---
        List<dynamic> rawHistory = data['history_accuracy'] ?? [];
        List<double> parsedHistory = rawHistory.map((e) => (e as num).toDouble()).toList();

        if (parsedHistory.isEmpty) {
          parsedHistory = [0, 0, 0, 0, 0, 0, 0];
        } else if (parsedHistory.length < 7) {
          parsedHistory = [
            ...List<double>.filled(7 - parsedHistory.length, 0),
            ...parsedHistory
          ];
        } else if (parsedHistory.length > 7) {
          parsedHistory = parsedHistory.sublist(parsedHistory.length - 7);
        }

        if (mounted) {
          setState(() {
            _fullName = shortName;
            _cefrLevel = data['current_cefr_level'] ?? 'A1';
            _streak = data['streak'] ?? 0;
            _wordsMastered = data['words_mastered'] ?? 0;
            _accuracyRate = (data['accuracy_rate'] ?? 0.0).toDouble();
            _dueReviewCount = reviewCount;

            _wordsLearnedToday = tempWords;
            _quizzesTakenToday = tempQuizzes;
            _isWordsRewardClaimed = tempWordsClaimed;
            _isQuizzesRewardClaimed = tempQuizzesClaimed;
            _accuracyHistory = parsedHistory;

            _isLoading = false;
          });
        }

        String lastPopupDate = data['last_popup_date'] ?? '';
        if (lastPopupDate != todayStr && mounted) {
          WidgetsBinding.instance.addPostFrameCallback((_) => _showDailyReviewPopup());
          await _firestoreService.updateUserProfile(currentUser!.uid, {'last_popup_date': todayStr});
        }
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showDailyReviewPopup() {
    showDialog(
      context: context,
      barrierColor: Colors.black87,
      barrierDismissible: false,
      builder: (context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600, maxHeight: 800),
            child: const ClipRRect(borderRadius: BorderRadius.all(Radius.circular(24)), child: DailyReviewScreen(isPopup: true)),
          ),
        );
      },
    );
  }

  // --- HÀM NHẬN QUÀ THEO LOẠI NHIỆM VỤ ---
  Future<void> _handleClaimReward(String questType) async {
    if (currentUser == null) return;

    // Cập nhật UI ngay lập tức
    setState(() {
      if (questType == 'words') _isWordsRewardClaimed = true;
      if (questType == 'quizzes') _isQuizzesRewardClaimed = true;
    });

    // Gọi Backend cộng điểm
    await _firestoreService.claimDailyReward(currentUser!.uid, questType);

    if (mounted) {
      showNeonToast(context, 'You received +25 Bonus Points!', isSuccess: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width >= 900;

    return Scaffold(
      drawer: const AppDrawer(),
      appBar: AppBar(title: const Text('DASHBOARD', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 2))),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFFFF007F)))
          : SafeArea(
        child: isDesktop ? _buildDesktopLayout() : _buildMobileLayout(),
      ),
    );
  }

  Widget _buildDesktopLayout() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 7, child: SingleChildScrollView(padding: const EdgeInsets.all(32.0), child: _buildLearningSection())),
        Container(width: 1, color: Colors.white10),
        Expanded(flex: 3, child: SingleChildScrollView(padding: const EdgeInsets.all(32.0), child: _buildStatsSection())),
      ],
    );
  }

  Widget _buildMobileLayout() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildLearningSection(),
          const SizedBox(height: 40),
          const Divider(color: Colors.white10, thickness: 2),
          const SizedBox(height: 24),
          _buildStatsSection(),
        ],
      ),
    );
  }

  Widget _buildLearningSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Welcome back, $_fullName!', style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        const Text('Let\'s crush your English goals today.', style: TextStyle(color: Colors.white54, fontSize: 18)),
        const SizedBox(height: 40),

        Container(
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [const Color(0xFF151515), const Color(0xFFFF007F).withOpacity(0.2)], begin: Alignment.topLeft, end: Alignment.bottomRight),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFFFF007F).withOpacity(0.5), width: 2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.style, color: Color(0xFFFF007F), size: 48),
              const SizedBox(height: 16),
              const Text('Daily Vocabulary Review', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text('$_dueReviewCount words waiting for your review.', style: const TextStyle(color: Colors.white70, fontSize: 16)),
              const SizedBox(height: 24),
              NeonButton(
                text: 'START REVIEW NOW',
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DailyReviewScreen(isPopup: false))),
              ),
            ],
          ),
        ),
        const SizedBox(height: 32),

        const Text('Daily Quests', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),

        // --- HIỂN THỊ QUEST VÀ NÚT CLAIM TÍCH HỢP ---
        _buildQuestItem(
          icon: Icons.menu_book,
          title: 'Learn $TARGET_WORDS Words',
          current: _wordsLearnedToday,
          target: TARGET_WORDS,
          color: const Color(0xFF00E676),
          isClaimed: _isWordsRewardClaimed,
          onClaim: () => _handleClaimReward('words'),
        ),
        const SizedBox(height: 16),
        _buildQuestItem(
          icon: Icons.quiz,
          title: 'Take $TARGET_QUIZZES AI Quizzes',
          current: _quizzesTakenToday,
          target: TARGET_QUIZZES,
          color: const Color(0xFF00B0FF),
          isClaimed: _isQuizzesRewardClaimed,
          onClaim: () => _handleClaimReward('quizzes'),
        ),
        const SizedBox(height: 32),

        InkWell(
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ChatbotScreen())),
          borderRadius: BorderRadius.circular(24),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: const Color(0xFF151515),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: const Color(0xFFD500F9).withOpacity(0.5)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: const Color(0xFFD500F9).withOpacity(0.2), shape: BoxShape.circle),
                  child: const Icon(Icons.smart_toy, color: Color(0xFFD500F9), size: 32),
                ),
                const SizedBox(width: 24),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Text('AI Grammar Tutor', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                      SizedBox(height: 4),
                      Text('Ask any questions 24/7', style: TextStyle(color: Colors.white54, fontSize: 14)),
                    ],
                  ),
                ),
                const Icon(Icons.arrow_forward_ios, color: Colors.white54),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // THIẾT KẾ LẠI WIDGET QUEST ĐỂ CHỨA NÚT CLAIM
  Widget _buildQuestItem({
    required IconData icon,
    required String title,
    required int current,
    required int target,
    required Color color,
    required bool isClaimed,
    required VoidCallback onClaim,
  }) {
    double progress = (current / target).clamp(0.0, 1.0);
    bool isCompleted = progress >= 1.0;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: const Color(0xFF151515), borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white10)),
      child: Row(
        children: [
          Icon(icon, color: isCompleted ? color : color.withOpacity(0.5), size: 28),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(title, style: TextStyle(color: isCompleted ? Colors.white : Colors.white70, fontSize: 15, fontWeight: FontWeight.bold)),
                    Text('$current / $target', style: TextStyle(color: isCompleted ? color : Colors.white54, fontWeight: FontWeight.bold, fontSize: 14)),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 10,
                          backgroundColor: color.withOpacity(0.1),
                          valueColor: AlwaysStoppedAnimation<Color>(color),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    // TÍCH HỢP NÚT BẤM VÀO ĐÂY
                    if (isCompleted)
                      SizedBox(
                        height: 32,
                        child: isClaimed
                            ? ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white12,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          onPressed: null,
                          child: const Text('CLAIMED', style: TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.bold)),
                        )
                            : ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: color,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          onPressed: onClaim,
                          child: const Text('CLAIM', style: TextStyle(color: Colors.black87, fontSize: 12, fontWeight: FontWeight.bold)),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Expanded(
              child: Text(
                'Your Progress',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(color: const Color(0xFF00E676).withOpacity(0.2), borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFF00E676))),
              child: Text('Level: $_cefrLevel', style: const TextStyle(color: Color(0xFF00E676), fontWeight: FontWeight.bold)),
            ),
          ],
        ),
        const SizedBox(height: 24),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          // FIX LỖI OVERFLOW BẰNG CÁCH TĂNG CHILDA SPECT RATIO HOẶC FIX UI STAT CARD
          childAspectRatio: 1.0,
          children: [
            _buildStatCard('Streak', '$_streak', 'Days', Icons.local_fire_department, const Color(0xFFFF9100)),
            _buildStatCard('Mastered', '$_wordsMastered', 'Words', Icons.done_all, const Color(0xFF00E676)),
            _buildStatCard('Accuracy', '${_accuracyRate.toInt()}%', 'Avg', Icons.troubleshoot, const Color(0xFF00B0FF)),
            _buildStatCard('To Review', '$_dueReviewCount', 'Words', Icons.schedule, const Color(0xFFFF007F)),
          ],
        ),
        const SizedBox(height: 32),

        const Text('Accuracy Trend (Recent)', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),
        Container(
          height: 200,
          padding: const EdgeInsets.only(right: 16, top: 16, bottom: 8),
          decoration: BoxDecoration(color: const Color(0xFF151515), borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white10)),
          child: LineChart(
            LineChartData(
              gridData: FlGridData(show: false),
              titlesData: FlTitlesData(
                leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    getTitlesWidget: (value, meta) => Padding(
                      padding: const EdgeInsets.only(top: 8.0),
                      child: Text('Q${value.toInt() + 1}', style: const TextStyle(color: Colors.white38, fontSize: 12)),
                    ),
                    reservedSize: 30,
                  ),
                ),
              ),
              borderData: FlBorderData(show: false),
              minX: 0, maxX: 6, minY: 0, maxY: 100,
              lineBarsData: [
                LineChartBarData(
                  spots: List.generate(_accuracyHistory.length, (index) => FlSpot(index.toDouble(), _accuracyHistory[index])),
                  isCurved: true,
                  color: const Color(0xFF00B0FF),
                  barWidth: 4,
                  isStrokeCapRound: true,
                  dotData: FlDotData(show: true),
                  belowBarData: BarAreaData(
                    show: true,
                    gradient: LinearGradient(
                      colors: [const Color(0xFF00B0FF).withOpacity(0.3), Colors.transparent],
                      begin: Alignment.topCenter, end: Alignment.bottomCenter,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // FIX HOÀN TOÀN OVERFLOW BẰNG EXPANDED KẾT HỢP FITTED BOX
  Widget _buildStatCard(String title, String value, String unit, IconData icon, Color neonColor) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: const Color(0xFF151515), borderRadius: BorderRadius.circular(20), border: Border.all(color: neonColor.withOpacity(0.3))),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: neonColor, size: 28),
          const SizedBox(height: 8),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value, style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: Colors.white)),
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '$title\n($unit)',
              style: const TextStyle(fontSize: 12, color: Colors.white54, height: 1.2),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}