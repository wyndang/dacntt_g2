import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../services/firestore_service.dart';
import '../../widgets/neon_button.dart';
import '../../widgets/neon_toast.dart';
import '../syllabus/syllabus_flashcard_screen.dart'; // THÊM DÒNG NÀY: Màn hình thẻ 3D

class MyFlashcardListScreen extends StatefulWidget {
  final String topic;
  final Color neonColor;

  const MyFlashcardListScreen({super.key, required this.topic, required this.neonColor});

  @override
  State<MyFlashcardListScreen> createState() => _MyFlashcardListScreenState();
}

class _MyFlashcardListScreenState extends State<MyFlashcardListScreen> {
  final String? _uid = FirebaseAuth.instance.currentUser?.uid;
  final FirestoreService _firestoreService = FirestoreService();

  // Hiển thị Dialog thêm từ mới thủ công
  void _showAddWordDialog() {
    final wordController = TextEditingController();
    final pronController = TextEditingController();
    final transController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF151515),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: widget.neonColor)),
          title: Text('ADD TO ${widget.topic.toUpperCase()}', style: TextStyle(color: widget.neonColor, fontWeight: FontWeight.bold)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildTextField(wordController, 'Word (e.g. Resilient)'),
                const SizedBox(height: 12),
                _buildTextField(pronController, 'Pronunciation (e.g. /rɪˈzɪliənt/)'),
                const SizedBox(height: 12),
                _buildTextField(transController, 'Translation (e.g. Kiên cường)'),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('CANCEL', style: TextStyle(color: Colors.white54)),
            ),
            NeonButton(
              text: 'SAVE',
              onPressed: () async {
                if (wordController.text.isEmpty || transController.text.isEmpty) {
                  showNeonToast(context, 'Word and Translation are required!', isSuccess: false);
                  return;
                }
                if (_uid != null) {
                  await _firestoreService.addMyFlashcard(_uid!, {
                    'word': wordController.text.trim(),
                    'pronunciation': pronController.text.trim(),
                    'translation': transController.text.trim(),
                    'topic': widget.topic,
                  });
                  if (mounted) {
                    Navigator.pop(context);
                    showNeonToast(context, 'Flashcard saved!', isSuccess: true);
                  }
                }
              },
            ),
          ],
        );
      },
    );
  }

  Widget _buildTextField(TextEditingController controller, String hint) {
    return TextField(
      controller: controller,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Colors.white38),
        filled: true,
        fillColor: const Color(0xFF1E1E1E),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
      ),
    );
  }

  // --- TÍNH NĂNG MỚI 1: CHUYỂN DỮ LIỆU SANG FLASHCARD 3D ---
  void _openFlashcard3DMode(List<QueryDocumentSnapshot> docs) {
    if (docs.isEmpty) return;

    List<Map<String, dynamic>> wordsFor3D = [];
    for (var doc in docs) {
      final data = doc.data() as Map<String, dynamic>;
      wordsFor3D.add({
        'en': data['word'] ?? '',
        'phonetic': data['pronunciation'] ?? '',
        'vi': data['translation'] ?? '',
        'example': '', // Custom flashcard thường không có ví dụ dài
      });
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SyllabusFlashcardScreen(
          title: widget.topic,
          words: wordsFor3D,
        ),
      ),
    );
  }

  // --- TÍNH NĂNG MỚI 2: ĐẨY VÀO SM-2 DAILY REVIEW ---
  Future<void> _pushToSmartReview(List<QueryDocumentSnapshot> docs) async {
    if (_uid == null || docs.isEmpty) return;

    showDialog(context: context, barrierDismissible: false, builder: (_) => Center(child: CircularProgressIndicator(color: widget.neonColor)));

    try {
      for (var doc in docs) {
        final data = doc.data() as Map<String, dynamic>;

        // Đóng gói data để lưu vào SM-2
        Map<String, dynamic> sm2Data = {
          'target_word': data['word'] ?? '',
          'answer': data['translation'] ?? '',
          'question': 'Từ vựng cá nhân: ${widget.topic}'
        };

        // Lưu thẳng vào hàm saveQuizMistake (Hàm này ép thẻ về repetitions = 0, tức là ngày mai sẽ phải ôn)
        await _firestoreService.saveQuizMistake(_uid!, sm2Data);
      }

      if (mounted) {
        Navigator.pop(context); // Tắt loading
        showNeonToast(context, 'Đã đưa ${docs.length} từ vào Lịch Ôn Tập (Daily Review)!', isSuccess: true);
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        showNeonToast(context, 'Có lỗi xảy ra khi đẩy vào SM-2', isSuccess: false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      appBar: AppBar(
        title: Text(widget.topic.toUpperCase(), style: TextStyle(fontWeight: FontWeight.bold, color: widget.neonColor, letterSpacing: 2)),
        backgroundColor: Colors.transparent,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddWordDialog,
        backgroundColor: widget.neonColor,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text('ADD WORD', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: _uid == null
                ? const Center(child: Text('Please login first.'))
                : StreamBuilder<QuerySnapshot>(
              stream: _firestoreService.getMyFlashcardsStream(_uid!, widget.topic),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return Center(child: CircularProgressIndicator(color: widget.neonColor));
                }
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.style, size: 64, color: Colors.white10),
                        const SizedBox(height: 16),
                        const Text('No flashcards yet.', style: TextStyle(color: Colors.white54, fontSize: 18)),
                        const Text('Click + to add your own words.', style: TextStyle(color: Colors.white38)),
                      ],
                    ),
                  );
                }

                final cards = snapshot.data!.docs;

                return Column(
                  children: [
                    // --- BỔ SUNG: KHU VỰC CÁC NÚT TƯƠNG TÁC ---
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                      decoration: const BoxDecoration(
                          color: Color(0xFF151515),
                          border: Border(bottom: BorderSide(color: Colors.white10))
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: widget.neonColor.withOpacity(0.2),
                                side: BorderSide(color: widget.neonColor),
                                padding: const EdgeInsets.symmetric(vertical: 12),
                              ),
                              icon: Icon(Icons.view_carousel, color: widget.neonColor),
                              label: Text('HỌC BỘ TỪ NÀY', style: TextStyle(color: widget.neonColor, fontWeight: FontWeight.bold)),
                              onPressed: () => _openFlashcard3DMode(cards),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFFFF9100),
                                padding: const EdgeInsets.symmetric(vertical: 12),
                              ),
                              icon: const Icon(Icons.schedule, color: Colors.black87),
                              label: const Text('ÔN TẬP SM-2', style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold)),
                              onPressed: () => _pushToSmartReview(cards),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // --- DANH SÁCH TỪ VỰNG CŨ CỦA BẠN ---
                    Expanded(
                      child: ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: cards.length,
                        itemBuilder: (context, index) {
                          final cardData = cards[index].data() as Map<String, dynamic>;
                          final docId = cards[index].id;

                          return Card(
                            color: const Color(0xFF151515),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: BorderSide(color: Colors.white.withOpacity(0.05)),
                            ),
                            margin: const EdgeInsets.only(bottom: 12),
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                              title: Text(cardData['word'] ?? '', style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const SizedBox(height: 4),
                                  Text(cardData['pronunciation'] ?? '', style: const TextStyle(color: Colors.white54, fontStyle: FontStyle.italic)),
                                  const SizedBox(height: 4),
                                  Text(cardData['translation'] ?? '', style: TextStyle(color: widget.neonColor)),
                                ],
                              ),
                              trailing: IconButton(
                                icon: const Icon(Icons.delete_outline, color: Colors.white38),
                                onPressed: () async {
                                  await _firestoreService.deleteMyFlashcard(_uid!, docId);
                                  if (mounted) showNeonToast(context, 'Deleted!', isSuccess: true);
                                },
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}