import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../widgets/app_drawer.dart';
import 'topic_decks_screen.dart';

class DeckListScreen extends StatefulWidget {
  const DeckListScreen({super.key});

  @override
  State<DeckListScreen> createState() => _DeckListScreenState();
}

class _DeckListScreenState extends State<DeckListScreen> {

  // BẢNG MÀU ĐA SẮC CHO CÁC CHỦ ĐỀ
  final List<Color> _palette = [
    const Color(0xFF00B0FF), // Xanh dương
    const Color(0xFFFF007F), // Hồng Neon
    const Color(0xFF00E676), // Xanh lá
    const Color(0xFFFF9100), // Cam
    const Color(0xFFD500F9), // Tím
    const Color(0xFF00E5FF), // Xanh Cyan
    const Color(0xFFFFD600), // Vàng
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      drawer: const AppDrawer(),
      appBar: AppBar(
        title: const Text('THƯ VIỆN CHỦ ĐỀ', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 2)),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance.collection('public_decks').snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator(color: Color(0xFF00B0FF)));
                }
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return const Center(child: Text("Đang cập nhật kho từ vựng...", style: TextStyle(color: Colors.white54)));
                }

                final decks = snapshot.data!.docs;

                Map<String, List<Map<String, dynamic>>> groupedByTopic = {};
                Map<String, String> topicDisplayNames = {};

                for (var doc in decks) {
                  final data = doc.data() as Map<String, dynamic>;
                  String topicId = data['topic_id'] ?? 'unknown';
                  String title = data['title'] ?? 'Chủ đề';
                  String displayName = title.split(' - ').first;

                  if (!groupedByTopic.containsKey(topicId)) {
                    groupedByTopic[topicId] = [];
                    topicDisplayNames[topicId] = displayName;
                  }
                  groupedByTopic[topicId]!.add(data);
                }

                final topicIds = groupedByTopic.keys.toList();

                return ListView.builder(
                  padding: const EdgeInsets.all(24),
                  itemCount: topicIds.length,
                  itemBuilder: (context, index) {
                    String tId = topicIds[index];
                    String tName = topicDisplayNames[tId]!;
                    List<Map<String, dynamic>> tDecks = groupedByTopic[tId]!;

                    // LẤY MÀU TỪ BẢNG MÀU (Luân phiên xoay vòng)
                    Color cardColor = _palette[index % _palette.length];

                    return GestureDetector(
                      onTap: () {
                        Navigator.push(context, MaterialPageRoute(
                            builder: (_) => TopicDecksScreen(
                              topicName: tName,
                              decks: tDecks,
                              themeColor: cardColor, // Truyền màu này sang màn hình con
                            )
                        ));
                      },
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 20),
                        decoration: BoxDecoration(
                          color: const Color(0xFF151515),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: cardColor.withOpacity(0.5), width: 2),
                          boxShadow: [
                            BoxShadow(color: cardColor.withOpacity(0.15), blurRadius: 15)
                          ],
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.all(20),
                          leading: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                                color: cardColor.withOpacity(0.2),
                                shape: BoxShape.circle
                            ),
                            child: Icon(Icons.category, color: cardColor, size: 32),
                          ),
                          title: Text(tName, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 8.0),
                            child: Text('${tDecks.length} Bộ từ vựng (A1 - C2)', style: const TextStyle(color: Colors.white54, fontSize: 14)),
                          ),
                          trailing: Icon(Icons.arrow_forward_ios, color: cardColor),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}