import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import '../../widgets/neon_toast.dart';
import '../dashboard/dashboard_screen.dart';

class AiQuizReviewScreen extends StatefulWidget {
  final List<Map<String, dynamic>> reviewData;

  const AiQuizReviewScreen({super.key, required this.reviewData});

  @override
  State<AiQuizReviewScreen> createState() => _AiQuizReviewScreenState();
}

class _AiQuizReviewScreenState extends State<AiQuizReviewScreen> {
  final FlutterTts flutterTts = FlutterTts();

  @override
  void initState() {
    super.initState();
    _initTts();
  }

  Future<void> _initTts() async {
    await flutterTts.setLanguage("en-US");
    await flutterTts.setSpeechRate(0.4);
  }

  Future<void> _speak(String text) async {
    await flutterTts.speak(text);
  }

  @override
  void dispose() {
    flutterTts.stop();
    super.dispose();
  }

  Future<void> _askAiToExplain(BuildContext context, Map<String, dynamic> item) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator(color: Color(0xFFD500F9))),
    );

    try {
      final url = Uri.parse('http://127.0.0.1:8000/quiz/explain');
      final response = await http.post(
        url,
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "question": item['question'],
          "type": item['type'],
          "user_answer": item['user_answer'],
          "correct_answer": item['correct_answer'],
        }),
      ).timeout(const Duration(seconds: 15));

      if (context.mounted) Navigator.pop(context);

      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        if (context.mounted) {
          _showExplanationBottomSheet(context, item, data['explanation']);
        }
      } else {
        throw Exception("Server Error");
      }
    } catch (e) {
      if (context.mounted) {
        Navigator.pop(context);
        showNeonToast(context, 'AI is currently busy. Try again later.', isSuccess: false);
      }
    }
  }

  void _showExplanationBottomSheet(BuildContext context, Map<String, dynamic> item, String explanation) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      // GIỚI HẠN CHIỀU RỘNG CHO BOTTOM SHEET TRÊN MÀN HÌNH LỚN
      constraints: const BoxConstraints(maxWidth: 800),
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.7,
          minChildSize: 0.5,
          maxChildSize: 0.9,
          builder: (_, controller) {
            return Container(
              padding: const EdgeInsets.all(24),
              decoration: const BoxDecoration(
                color: Color(0xFF151515),
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                border: Border(top: BorderSide(color: Color(0xFFD500F9), width: 2)),
              ),
              child: ListView(
                controller: controller,
                physics: const BouncingScrollPhysics(),
                children: [
                  Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(10)))),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('AI EXPLANATION', style: TextStyle(color: Color(0xFFD500F9), fontSize: 20, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
                      IconButton(
                        icon: const Icon(Icons.volume_up, color: Color(0xFF00E676), size: 32),
                        tooltip: 'Listen to Correct Answer',
                        onPressed: () => _speak(item['correct_answer']),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text('Question: "${item['question']}"', style: const TextStyle(color: Colors.white54, fontSize: 16, fontStyle: FontStyle.italic)),
                  const SizedBox(height: 24),

                  _parseAiExplanation(explanation),

                  const SizedBox(height: 40),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _parseAiExplanation(String text) {
    List<Widget> spans = [];
    List<String> lines = text.split('\n');

    for (String line in lines) {
      line = line.trim();
      if (line.isEmpty) {
        spans.add(const SizedBox(height: 8));
        continue;
      }

      if (line.startsWith('/') && line.endsWith('/')) {
        spans.add(
          Container(
            margin: const EdgeInsets.only(bottom: 16, top: 8),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFF00E676).withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF00E676).withOpacity(0.5)),
            ),
            child: Text(
              line,
              style: const TextStyle(color: Color(0xFF00E676), fontSize: 22, fontStyle: FontStyle.italic, letterSpacing: 1.5),
            ),
          ),
        );
      }
      else if (line.startsWith('-')) {
        spans.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 12.0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 4.0, right: 12.0),
                  child: Icon(Icons.arrow_forward_ios, color: Color(0xFFD500F9), size: 14),
                ),
                Expanded(child: Text(line.substring(1).trim(), style: const TextStyle(color: Colors.white, fontSize: 16, height: 1.5))),
              ],
            ),
          ),
        );
      }
      else {
        bool isHeader = line == line.toUpperCase() && line.length < 50;
        spans.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 8.0, top: 4.0),
            child: Text(
              line,
              style: TextStyle(
                color: isHeader ? const Color(0xFF00B0FF) : Colors.white,
                fontSize: isHeader ? 16 : 16,
                fontWeight: isHeader ? FontWeight.bold : FontWeight.normal,
                letterSpacing: isHeader ? 1.0 : 0.0,
                height: 1.5,
              ),
            ),
          ),
        );
      }
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: spans);
  }

  @override
  Widget build(BuildContext context) {
    int totalCorrect = widget.reviewData.where((e) => e['is_correct'] == true).length;

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      appBar: AppBar(
        title: const Text('QUIZ REVIEW', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.5)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const DashboardScreen()), (route) => false),
        ),
      ),
      body: SafeArea(
        // ÉP CHÍNH GIỮA VÀ GIỚI HẠN CHIỀU RỘNG TRÊN WEB/DESKTOP
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Total Accuracy:', style: TextStyle(color: Colors.white54, fontSize: 16)),
                      Text(
                        '$totalCorrect / ${widget.reviewData.length}',
                        style: const TextStyle(color: Color(0xFF00E676), fontSize: 24, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 8.0),
                    itemCount: widget.reviewData.length,
                    itemBuilder: (context, index) {
                      final item = widget.reviewData[index];
                      final isCorrect = item['is_correct'] == true;

                      return Container(
                        margin: const EdgeInsets.only(bottom: 16),
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: const Color(0xFF151515),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: isCorrect ? const Color(0xFF00E676).withOpacity(0.3) : const Color(0xFFFF1744).withOpacity(0.3), width: 1.5),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Q${index + 1}. ', style: const TextStyle(color: Color(0xFF00B0FF), fontWeight: FontWeight.bold, fontSize: 16)),
                                Expanded(child: Text(item['question'], style: const TextStyle(color: Colors.white, fontSize: 16))),
                              ],
                            ),
                            const SizedBox(height: 16),

                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(color: isCorrect ? const Color(0xFF00E676).withOpacity(0.1) : const Color(0xFFFF1744).withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                              child: Row(
                                children: [
                                  Icon(isCorrect ? Icons.check_circle : Icons.cancel, color: isCorrect ? const Color(0xFF00E676) : const Color(0xFFFF1744), size: 20),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Your Answer: ${item['user_answer'].toString().isEmpty ? "None" : item['user_answer']}',
                                      style: TextStyle(color: isCorrect ? const Color(0xFF00E676) : const Color(0xFFFF1744), fontWeight: FontWeight.bold, fontSize: 15),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            if (!isCorrect) ...[
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(8)),
                                child: Row(
                                  children: [
                                    const Icon(Icons.check_box, color: Colors.white54, size: 20),
                                    const SizedBox(width: 8),
                                    Expanded(child: Text('Correct Answer: ${item['correct_answer']}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15))),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),

                              Align(
                                alignment: Alignment.centerRight,
                                child: ElevatedButton.icon(
                                  icon: const Icon(Icons.psychology, color: Colors.white),
                                  label: const Text('ASK AI WHY?', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFFD500F9),
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  ),
                                  onPressed: () => _askAiToExplain(context, item),
                                ),
                              ),
                            ]
                          ],
                        ),
                      );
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
}