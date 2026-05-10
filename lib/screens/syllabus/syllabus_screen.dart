import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../services/firestore_service.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/neon_toast.dart';
import 'adaptive_practice_screen.dart';
import 'syllabus_flashcard_screen.dart';

class SyllabusScreen extends StatefulWidget {
  const SyllabusScreen({super.key});

  @override
  State<SyllabusScreen> createState() => _SyllabusScreenState();
}

class _SyllabusScreenState extends State<SyllabusScreen> {
  final String? uid = FirebaseAuth.instance.currentUser?.uid;
  String selectedLevel = "A1";
  List<Map<String, dynamic>> modules = [];
  bool isLoading = true;
  bool isFirstLoad = true;
  int unlockedModuleId = 1;

  final List<String> availableLevels = ["A1", "A2", "B1", "B2", "C1", "C2"];

  final List<Color> _moduleColors = [
    const Color(0xFF00E676), const Color(0xFF00B0FF), const Color(0xFFFF9100),
    const Color(0xFFD500F9), const Color(0xFFFF3D00), const Color(0xFF1DE9B6), const Color(0xFFFFD700),
  ];

  @override
  void initState() {
    super.initState();
    _loadProgressAndSyllabus();
  }

  Color _getLevelColor(String level) {
    switch (level.toUpperCase()) {
      case 'A1': return const Color(0xFF00E676);
      case 'A2': return const Color(0xFF00B0FF);
      case 'B1': return const Color(0xFFFFD600);
      case 'B2': return const Color(0xFFFF9100);
      case 'C1': return const Color(0xFFFF3D00);
      case 'C2': return const Color(0xFFFF0055);
      default: return const Color(0xFF00E676);
    }
  }

  Future<void> _loadProgressAndSyllabus() async {
    if (uid == null) return;
    setState(() => isLoading = true);

    try {
      final profile = await FirestoreService().getUserProfile(uid!);
      if (profile.exists && profile.data() != null) {
        final data = profile.data() as Map<String, dynamic>;

        if (isFirstLoad) {
          selectedLevel = data['current_cefr_level'] ?? 'A1';
          isFirstLoad = false;
        }

        Map<String, dynamic> progress = data['module_progress'] != null
            ? Map<String, dynamic>.from(data['module_progress']) : {};

        unlockedModuleId = progress[selectedLevel] ?? 1;
      }

      final snapshot = await FirebaseFirestore.instance
          .collection('syllabus')
          .doc(selectedLevel)
          .collection('modules')
          .orderBy('module_id')
          .get(const GetOptions(source: Source.serverAndCache));

      setState(() {
        modules = snapshot.docs.map((doc) => doc.data()).toList();
        isLoading = false;
      });
    } catch (e) {
      setState(() => isLoading = false);
      if (mounted) showNeonToast(context, 'Lỗi tải lộ trình.', isSuccess: false);
    }
  }

  void _showChangeLevelDialog() {
    String tempLevel = selectedLevel;

    showDialog(
        context: context,
        builder: (ctx) => StatefulBuilder(
            builder: (context, setStateDialog) {
              Color dialogThemeColor = _getLevelColor(tempLevel);

              return Dialog(
                backgroundColor: Colors.transparent,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 400),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: const Color(0xFF151515),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: dialogThemeColor, width: 2),
                        boxShadow: [BoxShadow(color: dialogThemeColor.withOpacity(0.2), blurRadius: 20)],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.map_outlined, color: dialogThemeColor, size: 48),
                          const SizedBox(height: 16),
                          const Text('CHỌN LỘ TRÌNH MỚI', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 20)),
                          const SizedBox(height: 12),
                          const Text('Cập nhật cấp độ học sẽ mở khóa danh sách bài học tương ứng cho bạn.', style: TextStyle(color: Colors.white70, height: 1.5), textAlign: TextAlign.center),
                          const SizedBox(height: 24),

                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            decoration: BoxDecoration(color: const Color(0xFF1E1E1E), borderRadius: BorderRadius.circular(12)),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                isExpanded: true,
                                value: tempLevel,
                                dropdownColor: const Color(0xFF1E1E1E),
                                icon: Icon(Icons.arrow_drop_down, color: dialogThemeColor),
                                items: availableLevels.map((l) {
                                  Color itemColor = _getLevelColor(l);
                                  return DropdownMenuItem(value: l, child: Center(child: Text(l, style: TextStyle(color: itemColor, fontSize: 18, fontWeight: FontWeight.bold))));
                                }).toList(),
                                onChanged: (val) => setStateDialog(() => tempLevel = val!),
                              ),
                            ),
                          ),
                          const SizedBox(height: 32),
                          Row(
                            children: [
                              Expanded(child: TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('HỦY', style: TextStyle(color: Colors.white54, fontWeight: FontWeight.bold)))),
                              const SizedBox(width: 12),
                              Expanded(
                                child: ElevatedButton(
                                    style: ElevatedButton.styleFrom(backgroundColor: dialogThemeColor, padding: const EdgeInsets.symmetric(vertical: 12), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                                    onPressed: () async {
                                      if (tempLevel != selectedLevel && uid != null) {
                                        Navigator.pop(ctx);
                                        setState(() { selectedLevel = tempLevel; isLoading = true; });
                                        await FirestoreService().updateUserProfile(uid!, {'current_cefr_level': tempLevel});
                                        _loadProgressAndSyllabus();
                                        if (mounted) showNeonToast(context, 'Đã tải lộ trình $tempLevel', isSuccess: true);
                                      } else {
                                        Navigator.pop(ctx);
                                      }
                                    },
                                    child: const Text('ĐỒNG Ý', style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold))
                                ),
                              ),
                            ],
                          )
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }
        )
    );
  }

  void _startTest(int moduleId, List<dynamic> rawWords, String moduleTitle) {
    if (rawWords.isEmpty) {
      showNeonToast(context, 'Bài học này chưa có từ vựng!', isSuccess: false);
      return;
    }

    List<String> allEnWords = rawWords.map((w) => (w as Map<String, dynamic>)['en'].toString()).toList();
    List<String> allViWords = rawWords.map((w) => (w as Map<String, dynamic>)['vi'].toString()).toList();
    List<Map<String, dynamic>> generatedQuestions = [];

    for (var rawWord in rawWords) {
      final wordData = rawWord as Map<String, dynamic>;
      String en = wordData['en'] ?? '';
      String vi = wordData['vi'] ?? '';
      String ex = wordData['example'] ?? '';

      int questionType = (generatedQuestions.length) % 4;

      if (questionType == 0) {
        List<String> options = [vi];
        var shuffledVi = List<String>.from(allViWords)..shuffle();
        for (var wrongVi in shuffledVi) {
          if (wrongVi != vi && options.length < 4) options.add(wrongVi);
        }
        options.shuffle();
        generatedQuestions.add({'type': 'multiple_choice', 'question': 'Nghĩa của từ "$en" là gì?', 'options': options, 'answer': vi, 'target_word': en});

      } else if (questionType == 1) {
        generatedQuestions.add({'type': 'listening_fill_blank', 'question': 'Nghe và gõ lại từ vựng chính xác:', 'audio_text': en, 'answer': en, 'target_word': en});

      } else if (questionType == 2) {
        generatedQuestions.add({
          'type': 'speaking',
          'question': 'Nhấn nút Micro và phát âm to từ vựng sau:',
          'target_word': en,
          'answer': en,
        });

      } else {
        if (ex.isNotEmpty && ex.toLowerCase().contains(en.toLowerCase())) {
          String blankExample = ex.replaceAll(RegExp(en, caseSensitive: false), '___');
          generatedQuestions.add({'type': 'fill_blank', 'question': 'Điền từ vựng thích hợp vào chỗ trống:\n\n$blankExample', 'answer': en, 'target_word': en});
        } else {
          List<String> options = [en];
          var shuffledEn = List<String>.from(allEnWords)..shuffle();
          for (var wrongEn in shuffledEn) {
            if (wrongEn != en && options.length < 4) options.add(wrongEn);
          }
          options.shuffle();
          generatedQuestions.add({'type': 'multiple_choice', 'question': 'Từ nào có nghĩa là "$vi"?', 'options': options, 'answer': en, 'target_word': en});
        }
      }
    }
    generatedQuestions.shuffle();
    Navigator.push(context, MaterialPageRoute(builder: (_) => AdaptivePracticeScreen(topic: moduleTitle, questions: generatedQuestions, moduleId: moduleId, level: selectedLevel))).then((_) => _loadProgressAndSyllabus());
  }

  // ====================================================================
  // HỘP THOẠI MỞ KHÓA BÀI HỌC BẰNG XU (PAY TO SKIP)
  // ====================================================================
  void _showUnlockDialog(int moduleId, String moduleTitle) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF151515),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Color(0xFFFFD700), width: 2),
        ),
        title: const Row(
          children: [
            Icon(Icons.lock_open, color: Color(0xFFFFD700), size: 28),
            SizedBox(width: 10),
            Text("Mở Khóa Nhanh", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Text(
          "Bài học '$moduleTitle' hiện đang bị khóa.\n\nBạn có muốn dùng 100 Xu để mở khóa và học ngay lập tức không?",
          style: const TextStyle(color: Colors.white70, fontSize: 16),
        ),
        actionsPadding: const EdgeInsets.all(16),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Hủy", style: TextStyle(color: Colors.white38)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFFD700),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () async {
              if (uid != null) {
                // Gọi hàm trừ 100 Xu và mở khóa bài học
                bool success = await FirestoreService().unlockModuleWithXu(uid!, selectedLevel, moduleId, 100);

                if (mounted) Navigator.pop(ctx);

                if (success) {
                  if (mounted) showNeonToast(context, "Mở khóa thành công!", isSuccess: true);
                  // Reload lại map
                  _loadProgressAndSyllabus();
                } else {
                  if (mounted) showNeonToast(context, "Bạn không đủ Xu! Hãy nạp thêm.", isSuccess: false);
                }
              }
            },
            child: const Text("Mở khóa (100 Xu)", style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Color headerColor = _getLevelColor(selectedLevel);

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      drawer: const AppDrawer(),
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('LEARNING MAP: ', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, letterSpacing: 1.5)),
            InkWell(
              onTap: _showChangeLevelDialog,
              borderRadius: BorderRadius.circular(12),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(color: headerColor.withOpacity(0.2), borderRadius: BorderRadius.circular(12), border: Border.all(color: headerColor)),
                child: Row(
                  children: [
                    Text(selectedLevel, style: TextStyle(color: headerColor, fontWeight: FontWeight.bold, fontSize: 18)),
                    const SizedBox(width: 4),
                    Icon(Icons.edit, color: headerColor, size: 16),
                  ],
                ),
              ),
            ),
          ],
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: isLoading
                ? Center(child: CircularProgressIndicator(color: headerColor))
                : modules.isEmpty
                ? const Center(child: Text("Chưa có dữ liệu bài học.", style: TextStyle(color: Colors.white54)))
                : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: const Color(0xFF151515),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: headerColor.withOpacity(0.3)),
                      boxShadow: [BoxShadow(color: headerColor.withOpacity(0.1), blurRadius: 20)],
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.stars, color: headerColor, size: 40),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Cấp độ $selectedLevel', style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                              const SizedBox(height: 4),
                              Text('Hoàn thành bài Test với 100% điểm để mở khóa chặng tiếp theo nhé!', style: TextStyle(color: headerColor.withOpacity(0.8), fontSize: 14)),
                            ],
                          ),
                        )
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                    itemCount: modules.length,
                    itemBuilder: (context, index) {
                      final module = modules[index];
                      int modId = module['module_id'];

                      Color moduleColor = _moduleColors[index % _moduleColors.length];

                      bool isCompleted = modId < unlockedModuleId;
                      bool isCurrent = modId == unlockedModuleId;
                      bool isLocked = modId > unlockedModuleId;

                      return _buildModuleCard(module, moduleColor, isCompleted, isCurrent, isLocked);
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildModuleCard(Map<String, dynamic> module, Color moduleColor, bool isCompleted, bool isCurrent, bool isLocked) {
    Color borderColor = isCurrent ? moduleColor : (isCompleted ? moduleColor.withOpacity(0.4) : Colors.white10);
    Color bgColor = isCurrent ? const Color(0xFF151515) : (isCompleted ? const Color(0xFF1E1E1E) : const Color(0xFF0F0F0F));
    Color textColor = isLocked ? Colors.white38 : Colors.white;

    return GestureDetector(
      // --- SỰ KIỆN CLICK: NẾU BÀI KHÓA THÌ HỎI MUA ---
      onTap: () {
        if (isLocked) {
          _showUnlockDialog(module['module_id'], module['title']);
        }
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 24),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: borderColor, width: isCurrent ? 2 : 1),
          boxShadow: isCurrent ? [BoxShadow(color: moduleColor.withOpacity(0.2), blurRadius: 15, spreadRadius: 2)] : [],
        ),
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 56, height: 56,
                    decoration: BoxDecoration(
                        color: isCurrent ? moduleColor.withOpacity(0.2) : (isCompleted ? moduleColor.withOpacity(0.1) : Colors.white10),
                        shape: BoxShape.circle
                    ),
                    child: Center(
                      child: isLocked
                          ? const Icon(Icons.lock, color: Colors.white38)
                          : (isCompleted
                          ? Icon(Icons.check, color: moduleColor, size: 28)
                          : Text('${module['module_id']}', style: TextStyle(color: moduleColor, fontSize: 24, fontWeight: FontWeight.bold))),
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (isCurrent)
                          Container(
                            margin: const EdgeInsets.only(bottom: 6),
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(color: moduleColor, borderRadius: BorderRadius.circular(8)),
                            child: const Text('CURRENT STAGE', style: TextStyle(color: Colors.black87, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1)),
                          ),
                        Text(module['title'], style: TextStyle(color: textColor, fontSize: 18, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 6),
                        Text('Bộ từ vựng: ${(module['words'] as List).length} từ', style: TextStyle(color: isLocked ? Colors.white24 : Colors.white54, fontSize: 14)),
                      ],
                    ),
                  ),
                ],
              ),

              if (!isLocked) ...[
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            side: BorderSide(color: moduleColor.withOpacity(0.7)),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))
                        ),
                        icon: Icon(Icons.style, color: moduleColor),
                        label: Text('HỌC TỪ', style: TextStyle(color: moduleColor, fontWeight: FontWeight.bold)),
                        onPressed: () {
                          Navigator.push(context, MaterialPageRoute(builder: (_) => SyllabusFlashcardScreen(title: module['title'], words: module['words'])));
                        },
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                            backgroundColor: moduleColor,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))
                        ),
                        icon: const Icon(Icons.quiz, color: Colors.black87),
                        label: const Text('LÀM TEST', style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold)),
                        onPressed: () => _startTest(module['module_id'], module['words'], module['title']),
                      ),
                    ),
                  ],
                )
              ]
            ],
          ),
        ),
      ),
    );
  }
}