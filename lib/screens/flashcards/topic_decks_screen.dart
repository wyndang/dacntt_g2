import 'package:flutter/material.dart';
import '../syllabus/syllabus_flashcard_screen.dart';

class TopicDecksScreen extends StatelessWidget {
  final String topicName;
  final List<Map<String, dynamic>> decks;
  final Color themeColor;

  const TopicDecksScreen({
    super.key,
    required this.topicName,
    required this.decks,
    this.themeColor = const Color(0xFF00B0FF),
  });

  // HÀM XÁC ĐỊNH MÀU SẮC DỰA TRÊN ĐỘ KHÓ (CEFR)
  Color _getLevelColor(String level) {
    switch (level.toUpperCase()) {
      case 'A1': return const Color(0xFF00E676); // Xanh lá (Dễ nhất)
      case 'A2': return const Color(0xFF81C784); // Xanh nhạt
      case 'B1': return const Color(0xFFFFD600); // Vàng
      case 'B2': return const Color(0xFFFF9100); // Cam
      case 'C1': return const Color(0xFFFF3D00); // Đỏ cam (Khó)
      case 'C2': return const Color(0xFFD500F9); // Tím (Siêu khó)
      default: return const Color(0xFF00B0FF);
    }
  }

  @override
  Widget build(BuildContext context) {
    decks.sort((a, b) => (a['level'] ?? '').compareTo(b['level'] ?? ''));

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      appBar: AppBar(
        title: Text(topicName.toUpperCase(), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, letterSpacing: 2)),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: ListView.builder(
              padding: const EdgeInsets.all(24),
              itemCount: decks.length,
              itemBuilder: (context, index) {
                final deck = decks[index];
                String level = deck['level'] ?? 'A1';
                List<dynamic> words = deck['words'] ?? [];

                // LẤY MÀU SẮC TƯƠNG ỨNG VỚI LEVEL NÀY
                Color levelColor = _getLevelColor(level);

                return Container(
                  margin: const EdgeInsets.only(bottom: 24),
                  decoration: BoxDecoration(
                    color: const Color(0xFF151515),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: levelColor.withOpacity(0.5), width: 2),
                    boxShadow: [BoxShadow(color: levelColor.withOpacity(0.1), blurRadius: 10, spreadRadius: 1)],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 50, height: 50,
                              decoration: BoxDecoration(color: levelColor.withOpacity(0.2), shape: BoxShape.circle),
                              child: Center(
                                child: Text(level, style: TextStyle(color: levelColor, fontSize: 18, fontWeight: FontWeight.bold)),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(deck['title'] ?? 'Bộ từ vựng', style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                                  const SizedBox(height: 4),
                                  Text('Số lượng: ${words.length} từ', style: const TextStyle(color: Colors.white54, fontSize: 14)),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              side: BorderSide(color: levelColor),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            icon: Icon(Icons.style, color: levelColor),
                            label: Text('HỌC TỪ VỰNG', style: TextStyle(color: levelColor, fontWeight: FontWeight.bold)),
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => SyllabusFlashcardScreen(
                                    title: deck['title'] ?? topicName,
                                    words: words,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}