import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../services/firestore_service.dart';
import 'reading_topic_screen.dart';
import '../dashboard/dashboard_screen.dart';
import '../../widgets/neon_toast.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart' show kIsWeb; // Để lấy IP cho Web
class ReadingQuizScreen extends StatefulWidget {
  final Map<String, dynamic> readingData;
  const ReadingQuizScreen({super.key, required this.readingData});

  @override
  State<ReadingQuizScreen> createState() => _ReadingQuizScreenState();
}

class _ReadingQuizScreenState extends State<ReadingQuizScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  late DateTime _startTime;

  Map<int, String> _userAnswers = {};
  bool _isSubmitted = false;

  // --- BIẾN CHO TÍNH NĂNG BÚT HIGHLIGHT ---
  Color _currentPenColor = Colors.yellowAccent.withOpacity(0.5);
  Map<int, Color> _userHighlights = {};
  List<String> _words = [];
  List<int> _wordStringOffsets = [];

  int _tempStartIndex = -1;
  int _tempEndIndex = -1;

  StateSetter? _dialogSetState;

  @override
  void initState() {
    super.initState();
    _startTime = DateTime.now();
    String content = widget.readingData['content']?.toString() ?? 'No content generated.';

    content = content.replaceAll(RegExp(r'</?(strong|b|em|i)>', caseSensitive: false), '');
    content = content.replaceAll('**', '');

    _words = content.split(' ');

    int currentOffset = 0;
    for (String w in _words) {
      _wordStringOffsets.add(currentOffset);
      currentOffset += w.length + 1;
    }
  }

  List<Map<String, dynamic>> get questions {
    var rawQuestions = widget.readingData['questions'];
    if (rawQuestions is List) {
      return List<Map<String, dynamic>>.from(rawQuestions);
    }
    return [];
  }

  void _updateHighlights() {
    setState(() {});
    if (_dialogSetState != null) _dialogSetState!(() {});
  }

  int _getWordIndexFromOffset(Offset localPosition, TextSpan textSpan, double maxWidth) {
    final TextPainter painter = TextPainter(
      text: textSpan,
      textDirection: TextDirection.ltr,
    );
    painter.layout(maxWidth: maxWidth);
    final position = painter.getPositionForOffset(localPosition);
    int textOffset = position.offset;

    for (int i = 0; i < _wordStringOffsets.length; i++) {
      if (i == _wordStringOffsets.length - 1) return i;
      if (textOffset >= _wordStringOffsets[i] && textOffset < _wordStringOffsets[i + 1]) return i;
    }
    return -1;
  }

  Widget _buildHighlightPalette(bool isMobile) {
    final List<Color> paletteColors = [
      Colors.yellowAccent.withOpacity(0.5),
      Colors.greenAccent.withOpacity(0.5),
      Colors.lightBlueAccent.withOpacity(0.5),
      Colors.pinkAccent.withOpacity(0.5),
    ];

    List<Widget> rowChildren = [
      const Icon(Icons.edit, color: Colors.white54, size: 16),
      const SizedBox(width: 8),
    ];

    for (int i = 0; i < paletteColors.length; i++) {
      Color color = paletteColors[i];
      bool isSelected = _currentPenColor == color;

      rowChildren.add(
          GestureDetector(
            onTap: () {
              _currentPenColor = color;
              _updateHighlights();
            },
            child: Container(
              margin: const EdgeInsets.only(right: 12),
              width: 24, height: 24,
              decoration: BoxDecoration(
                color: color.withOpacity(1.0),
                shape: BoxShape.circle,
                border: Border.all(color: isSelected ? Colors.white : Colors.transparent, width: 2),
                boxShadow: isSelected ? [BoxShadow(color: color, blurRadius: 8)] : [],
              ),
            ),
          )
      );
    }

    rowChildren.add(const Spacer());
    rowChildren.add(
        TextButton(
          onPressed: () {
            _userHighlights.clear();
            _updateHighlights();
          },
          child: const Text("Xóa nháp", style: TextStyle(color: Colors.redAccent, fontSize: 12)),
        )
    );

    if (isMobile) {
      rowChildren.add(const SizedBox(width: 8));
      rowChildren.add(
          IconButton(
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            icon: const Icon(Icons.fullscreen, color: Color(0xFF00B0FF), size: 28),
            onPressed: _openFullScreenText,
            tooltip: 'Phóng to văn bản',
          )
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: const BoxDecoration(
        color: Color(0xFF1E1E1E),
        borderRadius: BorderRadius.only(topLeft: Radius.circular(12), topRight: Radius.circular(12)),
      ),
      child: Row(children: rowChildren),
    );
  }

  Widget _buildDraggableText(BoxConstraints constraints) {
    List<String> aiHighlightedWords = [];
    var rawHighlight = widget.readingData['highlighted_words'];

    if (rawHighlight is List) {
      for (var item in rawHighlight) {
        if (item != null) aiHighlightedWords.add(item.toString().toLowerCase());
      }
    } else if (rawHighlight is String) {
      var parts = rawHighlight.split(',');
      for (var part in parts) aiHighlightedWords.add(part.trim().toLowerCase());
    }

    List<String> safeWords = _words;
    List<TextSpan> spans = [];

    for (int i = 0; i < safeWords.length; i++) {
      String word = safeWords[i];
      String cleanWord = word.replaceAll(RegExp(r'[^\w\s]'), '').toLowerCase();
      bool isAiHighlight = aiHighlightedWords.any((h) => h.isNotEmpty && cleanWord.contains(h));

      Color? bgColor = _userHighlights[i];

      if (_tempStartIndex != -1 && _tempEndIndex != -1) {
        int s = _tempStartIndex < _tempEndIndex ? _tempStartIndex : _tempEndIndex;
        int e = _tempStartIndex > _tempEndIndex ? _tempStartIndex : _tempEndIndex;
        if (i >= s && i <= e) bgColor = _currentPenColor;
      }

      spans.add(
        TextSpan(
          text: "$word ",
          style: TextStyle(
            color: isAiHighlight ? Colors.red : Colors.black87,
            fontWeight: isAiHighlight ? FontWeight.bold : FontWeight.w500,
            fontSize: 16,
            height: 1.8,
            backgroundColor: bgColor ?? Colors.transparent,
          ),
        ),
      );
    }

    final textSpan = TextSpan(children: spans);

    return GestureDetector(
      onPanStart: (details) {
        int idx = _getWordIndexFromOffset(details.localPosition, textSpan, constraints.maxWidth);
        if (idx != -1) {
          _tempStartIndex = idx;
          _tempEndIndex = idx;
          _updateHighlights();
        }
      },
      onPanUpdate: (details) {
        int idx = _getWordIndexFromOffset(details.localPosition, textSpan, constraints.maxWidth);
        if (idx != -1 && idx != _tempEndIndex) {
          _tempEndIndex = idx;
          _updateHighlights();
        }
      },
      onPanEnd: (details) {
        if (_tempStartIndex != -1 && _tempEndIndex != -1) {
          int s = _tempStartIndex < _tempEndIndex ? _tempStartIndex : _tempEndIndex;
          int e = _tempStartIndex > _tempEndIndex ? _tempStartIndex : _tempEndIndex;
          for(int i = s; i <= e; i++) {
            _userHighlights[i] = _currentPenColor;
          }
        }
        _tempStartIndex = -1;
        _tempEndIndex = -1;
        _updateHighlights();
      },
      onTapUp: (details) {
        int idx = _getWordIndexFromOffset(details.localPosition, textSpan, constraints.maxWidth);
        if (idx != -1) {
          if (_userHighlights[idx] == _currentPenColor) {
            _userHighlights.remove(idx);
          } else {
            _userHighlights[idx] = _currentPenColor;
          }
          _updateHighlights();
        }
      },
      child: RichText(text: textSpan),
    );
  }

  void _openFullScreenText() {
    showDialog(
        context: context,
        builder: (ctx) {
          return StatefulBuilder(
              builder: (context, setStateDialog) {
                _dialogSetState = setStateDialog;
                return Dialog(
                  insetPadding: const EdgeInsets.all(16),
                  backgroundColor: const Color(0xFF151515),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Padding(
                              padding: EdgeInsets.only(left: 16.0),
                              child: Text('READING PASSAGE', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                            ),
                            IconButton(
                              icon: const Icon(Icons.close, color: Colors.white),
                              onPressed: () {
                                _dialogSetState = null;
                                Navigator.pop(ctx);
                              },
                            )
                          ],
                        ),
                      ),
                      _buildHighlightPalette(false),
                      Expanded(
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(24),
                          decoration: const BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.only(bottomLeft: Radius.circular(16), bottomRight: Radius.circular(16))
                          ),
                          child: SingleChildScrollView(
                              child: LayoutBuilder(
                                builder: (context, constraints) => _buildDraggableText(constraints),
                              )
                          ),
                        ),
                      )
                    ],
                  ),
                );
              }
          );
        }
    ).then((_) {
      _dialogSetState = null;
      setState(() {});
    });
  }

  Widget _buildTextArea(bool isMobile) {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        children: [
          _buildHighlightPalette(isMobile),
          Expanded(
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: Colors.black, width: 3),
                borderRadius: const BorderRadius.only(
                    bottomLeft: Radius.circular(12),
                    bottomRight: Radius.circular(12)
                ),
              ),
              child: SingleChildScrollView(
                child: LayoutBuilder(
                  builder: (context, constraints) => _buildDraggableText(constraints),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ====================================================================
  // TÍNH NĂNG ASK AI WHY (DÀNH CHO VIP) ĐÃ ĐƯỢC KẾT NỐI API
  Future<void> _handleAskAiWhy(Map<String, dynamic> q) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final doc = await FirebaseFirestore.instance.collection('users').doc(uid).get();
    bool isVip = doc.data()?['is_vip'] ?? false;

    // KHI CHƯA LÀ VIP -> Hiển thị bảng nâng cấp
    if (!isVip) {
      if (mounted) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: const Color(0xFF151515),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: const BorderSide(color: Color(0xFFFFD600), width: 2),
            ),
            title: const Row(
              children: [
                Icon(Icons.workspace_premium, color: Color(0xFFFFD600), size: 28),
                SizedBox(width: 10),
                Text("Tính năng Premium", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ],
            ),
            content: const Text(
              "Tính năng 'Hỏi Cố vấn AI' giúp bạn phân tích sâu từng câu hỏi, giải nghĩa ngữ pháp phức tạp và mẹo làm bài IELTS.\n\nĐộc quyền dành cho tài khoản VIP!",
              style: TextStyle(color: Colors.white70, fontSize: 16),
            ),
            actionsPadding: const EdgeInsets.all(16),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text("Bỏ qua", style: TextStyle(color: Colors.white38)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFFD600),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () async {
                  bool success = await FirestoreService().upgradeToVIP(uid, 200);
                  if (mounted) Navigator.pop(ctx);
                  if (success) {
                    if (mounted) showNeonToast(context, "Nâng cấp VIP Thành Công!", isSuccess: true);
                  } else {
                    if (mounted) showNeonToast(context, "Bạn không đủ Xu để nâng cấp!", isSuccess: false);
                  }
                },
                child: const Text("Lên VIP ngay (200 Xu)", style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        );
      }
      return;
    }

    // KHI ĐÃ LÀ VIP -> Gọi API AI để giải thích

    // 1. Hiển thị Dialog Loading (Đang suy nghĩ...)
    showDialog(
      context: context,
      barrierDismissible: false, // Không cho tắt khi đang load
      builder: (ctx) => const AlertDialog(
        backgroundColor: Color(0xFF1A1A2E),
        content: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: Color(0xFFD500F9)),
            SizedBox(width: 20),
            Text("AI đang phân tích...", style: TextStyle(color: Colors.white)),
          ],
        ),
      ),
    );

    // 2. Gửi request lên Backend
    try {
      final String serverIp = kIsWeb ? '127.0.0.1' : '10.0.2.2';
      final response = await http.post(
        Uri.parse('http://$serverIp:8000/quiz/explain'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'type': 'Reading Comprehension',
          // Lồng đoạn văn vào câu hỏi để AI hiểu bối cảnh
          'question': "Based on the passage: '${widget.readingData['content'].toString().substring(0, 150)}...' \nQuestion: ${q['question']}",
          // Đáp án người dùng chọn (Nếu null thì mặc định là 'Không chọn')
          'user_answer': _userAnswers[widget.readingData['questions'].indexOf(q)] ?? 'Không chọn',          'correct_answer': q['correct_answer'] ?? '',
        }),
      ).timeout(const Duration(seconds: 30));

      if (mounted) Navigator.pop(context); // Đóng hộp thoại Loading

      if (response.statusCode == 200) {
        final resData = jsonDecode(utf8.decode(response.bodyBytes));
        String aiExplanation = resData['explanation'] ?? "Không có lời giải thích.";

        // 3. Hiển thị kết quả phân tích
        if (mounted) {
          showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
              backgroundColor: const Color(0xFF1A1A2E),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Color(0xFFD500F9), width: 2)),
              title: const Row(
                children: [
                  Icon(Icons.auto_awesome, color: Color(0xFFD500F9)),
                  SizedBox(width: 8),
                  Text("AI Tutor Phân Tích", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
                ],
              ),
              content: SingleChildScrollView(
                child: Text(
                  aiExplanation,
                  style: const TextStyle(color: Colors.white70, height: 1.5),
                ),
              ),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text("Đã hiểu", style: TextStyle(color: Color(0xFFD500F9), fontWeight: FontWeight.bold))
                )
              ],
            ),
          );
        }
      } else {
        if (mounted) showNeonToast(context, 'Lỗi kết nối AI: ${response.statusCode}', isSuccess: false);
      }
    } catch (e) {
      if (mounted) Navigator.pop(context); // Đóng Loading nếu lỗi
      if (mounted) showNeonToast(context, 'Lỗi Server hoặc Timeout!', isSuccess: false);
    }
  }
  Widget _buildQuestionsArea() {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      itemCount: questions.length,
      itemBuilder: (context, index) {
        final q = questions[index];
        String qType = q['type'] == 'tfng' ? 'True / False / Not Given' : 'Multiple Choice';

        List<dynamic> rawOptions = [];
        if (q['options'] is List) {
          rawOptions = q['options'];
        }

        List<Widget> questionColumn = [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Question ${index + 1}', style: const TextStyle(color: Color(0xFF00B0FF), fontWeight: FontWeight.bold, fontSize: 16)),
              Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(8)), child: Text(qType, style: const TextStyle(color: Colors.white54, fontSize: 12))),
            ],
          ),
          const SizedBox(height: 16),
          Text(q['question']?.toString() ?? '', style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w500)),
          const SizedBox(height: 24),
        ];

        for (int optIndex = 0; optIndex < rawOptions.length; optIndex++) {
          String opt = rawOptions[optIndex].toString();
          bool isSelected = _userAnswers[index] == opt;
          bool isCorrect = q['correct_answer']?.toString() == opt;

          Color btnColor = const Color(0xFF151515);
          Color borderColor = Colors.white10;

          if (_isSubmitted) {
            if (isCorrect) { btnColor = const Color(0xFF00E676).withOpacity(0.2); borderColor = const Color(0xFF00E676); }
            else if (isSelected && !isCorrect) { btnColor = const Color(0xFFFF0055).withOpacity(0.2); borderColor = const Color(0xFFFF0055); }
          } else if (isSelected) {
            borderColor = const Color(0xFF00B0FF);
          }

          questionColumn.add(
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: InkWell(
                  onTap: _isSubmitted ? null : () => setState(() => _userAnswers[index] = opt),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: double.infinity, padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: btnColor, borderRadius: BorderRadius.circular(12), border: Border.all(color: borderColor)),
                    child: Text(opt, style: const TextStyle(color: Colors.white, fontSize: 15)),
                  ),
                ),
              )
          );
        }

        if (_isSubmitted) {
          questionColumn.add(const SizedBox(height: 16));
          questionColumn.add(
              Container(
                padding: const EdgeInsets.all(16),
                width: double.infinity,
                decoration: BoxDecoration(color: Colors.white.withOpacity(0.05), borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white24)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("Explanation", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Text("${q['explanation'] ?? 'No explanation provided.'}", style: const TextStyle(color: Colors.white70, height: 1.5)),

                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.auto_awesome, color: Color(0xFFFFD600)),
                        label: const Text("Ask AI Why?", style: TextStyle(color: Color(0xFFFFD600), fontWeight: FontWeight.bold)),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Color(0xFFFFD600)),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        onPressed: () => _handleAskAiWhy(q),
                      ),
                    ),
                  ],
                ),
              )
          );
        }

        return Padding(
          padding: const EdgeInsets.only(bottom: 40.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: questionColumn,
          ),
        );
      },
    );
  }

  // ====================================================================
  // ĐÃ LOẠI BỎ THƯỞNG XU ĐỂ TÁCH BIỆT TIỀN NẠP VÀ ĐIỂM HỌC TẬP
  // ====================================================================
  Future<void> _submitTest() async {
    final DateTime endTime = DateTime.now();
    final Duration duration = endTime.difference(_startTime);
    final String timeStr = "${duration.inMinutes}m ${duration.inSeconds % 60}s";

    int correctCount = 0;
    for (int i = 0; i < questions.length; i++) {
      if (_userAnswers[i] == questions[i]['correct_answer']?.toString()) {
        correctCount++;
      }
    }
    int incorrectCount = questions.length - correctCount;

    // Chỉ nhận XP từ việc làm bài
    int xpGained = correctCount * 10;

    setState(() => _isSubmitted = true);

    try {
      final String? uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid != null) {
        await _firestoreService.addXp(uid, xpGained);
        // Đã xóa hàm cộng xu ở đây

        final articleTitle = widget.readingData['title'] ?? 'Unknown Article';
        await FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .collection('reading_scores')
            .doc(articleTitle)
            .set({
          'score': correctCount,
          'total': questions.length,
          'timestamp': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
    } catch (e) {
      print("Lỗi khi cộng điểm lên Firebase: $e");
    }

    if (mounted) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          backgroundColor: const Color(0xFF151515),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: const BorderSide(color: Color(0xFF00E676), width: 1.5)
          ),
          title: const Column(
            children: [
              Icon(Icons.emoji_events, color: Color(0xFFFFD600), size: 60),
              SizedBox(height: 12),
              Text("KẾT QUẢ BÀI LÀM", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildResultRow("Thời gian:", timeStr, Colors.white70),
              _buildResultRow("Câu đúng:", "$correctCount", const Color(0xFF00E676)),
              _buildResultRow("Câu sai:", "$incorrectCount", const Color(0xFFFF3D00)),
              const Divider(color: Colors.white10, height: 32),
              const Text("PHẦN THƯỞNG", style: TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              Center(
                child: _buildRewardChip("+$xpGained XP", const Color(0xFFD500F9)),
              ),
            ],
          ),
          actions: [
            Center(
              child: TextButton(
                onPressed: () {
                  Navigator.pop(context);
                },
                child: const Text("XEM GIẢI THÍCH CHI TIẾT", style: TextStyle(color: Color(0xFF00B0FF), fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      );
    }
  }

  Widget _buildResultRow(String label, String value, Color valueColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.white54)),
          Text(value, style: TextStyle(color: valueColor, fontWeight: FontWeight.bold, fontSize: 16)),
        ],
      ),
    );
  }

  Widget _buildRewardChip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(color: color.withOpacity(0.2), borderRadius: BorderRadius.circular(20), border: Border.all(color: color)),
      child: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.bold)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(widget.readingData['title']?.toString() ?? 'Reading Test', style: const TextStyle(fontSize: 16)),
        backgroundColor: const Color(0xFF151515),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          bool isMobile = constraints.maxWidth <= 900;

          if (!isMobile) {
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1200),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 6, child: _buildTextArea(false)),
                    const VerticalDivider(color: Colors.white10, width: 2, thickness: 2),
                    Expanded(flex: 4, child: _buildQuestionsArea()),
                  ],
                ),
              ),
            );
          } else {
            return Column(
              children: [
                Expanded(flex: 45, child: _buildTextArea(true)),
                const Divider(color: Colors.white10, height: 2, thickness: 2),
                Expanded(flex: 55, child: _buildQuestionsArea()),
              ],
            );
          }
        },
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: _isSubmitted
              ? ElevatedButton(
              onPressed: () => Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const DashboardScreen()), (route) => false),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF00B0FF), padding: const EdgeInsets.symmetric(vertical: 16)),
              child: const Text('RETURN TO DASHBOARD', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold))
          )
              : ElevatedButton(
            onPressed: _userAnswers.length == questions.length ? _submitTest : null,
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF00E676), padding: const EdgeInsets.symmetric(vertical: 16)),
            child: const Text('SUBMIT TEST', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
          ),
        ),
      ),
    );
  }
}