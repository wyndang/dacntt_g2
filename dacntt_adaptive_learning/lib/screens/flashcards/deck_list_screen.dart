import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import '../../services/firestore_service.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/neon_toast.dart';
import '../adaptive_learning/flashcard_screen.dart';

class DeckListScreen extends StatefulWidget {
  const DeckListScreen({super.key});

  @override
  State<DeckListScreen> createState() => _DeckListScreenState();
}

class _DeckListScreenState extends State<DeckListScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  final String? uid = FirebaseAuth.instance.currentUser?.uid;
  bool _isLoading = true;
  List<Map<String, dynamic>> _allCombinedDecks = [];

  @override
  void initState() {
    super.initState();
    _fetchAllDecks();
  }

  Future<void> _fetchAllDecks() async {
    setState(() => _isLoading = true);
    try {
      List<Map<String, dynamic>> combined = [];
      final systemDecks = await FirebaseFirestore.instance.collection('decks').get();
      for (var doc in systemDecks.docs) {
        var data = doc.data(); data['id'] = doc.id; data['is_system'] = true;
        combined.add(data);
      }
      if (uid != null) {
        final userDecks = await FirebaseFirestore.instance.collection('users').doc(uid).collection('flashcard_decks').orderBy('created_at', descending: true).get();
        for (var doc in userDecks.docs) {
          var data = doc.data(); data['id'] = doc.id; data['is_system'] = false;
          combined.add(data);
        }
      }
      setState(() { _allCombinedDecks = combined; _isLoading = false; });
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _generateNewDeckWithAI() async {
    final TextEditingController topicController = TextEditingController();

    String? userInput = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xFF151515),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: Color(0xFF00B0FF))),
          title: const Text('GENERATE DECK (AI)', style: TextStyle(color: Colors.white)),
          content: TextField(
            controller: topicController,
            style: const TextStyle(color: Colors.white),
            decoration: const InputDecoration(hintText: 'E.g., Space Travel, du lịch...', hintStyle: TextStyle(color: Colors.white38)),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('CANCEL', style: TextStyle(color: Colors.white54))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF00B0FF)),
              onPressed: () => Navigator.pop(ctx, topicController.text.trim()),
              child: const Text('GENERATE', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        )
    );

    if (userInput == null || userInput.isEmpty) return;

    showDialog(context: context, barrierDismissible: false, builder: (_) => const Center(child: CircularProgressIndicator(color: Color(0xFF00B0FF))));

    try {
      final doc = await FirestoreService().getUserProfile(uid!);
      String cefr = 'A2';
      if (doc.exists && doc.data() != null) {
        final data = doc.data() as Map<String, dynamic>;
        cefr = data['current_cefr_level'] ?? 'A2';
      }

      final response = await http.post(
        Uri.parse('[http://127.0.0.1:8000/word/generate-deck](http://127.0.0.1:8000/word/generate-deck)'),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({"topic": userInput, "cefr_level": cefr}),
      ).timeout(const Duration(seconds: 25));

      if (mounted) Navigator.pop(context);

      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));

        // Lấy cấu trúc dữ liệu mới từ AI
        String broadCategory = data['deck']['broad_category'] ?? 'General';
        String baseDeckName = data['deck']['deck_name'] ?? userInput;
        List<dynamic> words = data['deck']['words'] ?? [];

        // Logic đánh số tự động
        int count = await FirestoreService().countDecksWithSameBaseName(uid!, baseDeckName);
        String finalTitle = count == 0 ? baseDeckName : '$baseDeckName ${count + 1}';

        await FirestoreService().saveFlashcardDeckSmart(uid!, finalTitle, baseDeckName, broadCategory, words);
        if (mounted) showNeonToast(context, 'Generated "$finalTitle" successfully!', isSuccess: true);

        _fetchAllDecks();
      } else {
        throw Exception("Server error");
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        showNeonToast(context, 'Failed to generate deck. Try again.', isSuccess: false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    Map<String, List<Map<String, dynamic>>> groupedDecks = {};
    for (var deck in _allCombinedDecks) {
      String topic = deck['topic'] ?? 'Other';
      if (!groupedDecks.containsKey(topic)) groupedDecks[topic] = [];
      groupedDecks[topic]!.add(deck);
    }

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      drawer: const AppDrawer(),
      appBar: AppBar(title: const Text('LIBRARY', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 2))),

      // NÚT ĐẶC MÀU NEON PHÁT SÁNG NẰM DƯỚI CÙNG
      floatingActionButton: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          boxShadow: [BoxShadow(color: const Color(0xFF00B0FF).withOpacity(0.6), blurRadius: 20, spreadRadius: 2)],
        ),
        child: FloatingActionButton.extended(
          onPressed: _generateNewDeckWithAI,
          backgroundColor: const Color(0xFF00B0FF),
          icon: const Icon(Icons.add, color: Colors.white, size: 24),
          label: const Text('GENERATE (AI)', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
        ),
      ),

      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: Color(0xFFFF007F)))
                : groupedDecks.isEmpty
                ? _buildEmptyState()
                : ListView.builder(
              padding: const EdgeInsets.only(left: 24, right: 24, top: 24, bottom: 100),
              physics: const BouncingScrollPhysics(),
              itemCount: groupedDecks.length,
              itemBuilder: (context, index) {
                String topic = groupedDecks.keys.elementAt(index);
                List<Map<String, dynamic>> decksInTopic = groupedDecks[topic]!;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 16, bottom: 12),
                      child: Text(topic.toUpperCase(), style: const TextStyle(color: Colors.white54, fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
                    ),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: MediaQuery.of(context).size.width > 800 ? 4 : (MediaQuery.of(context).size.width > 600 ? 3 : 2),
                        childAspectRatio: 0.85,
                        crossAxisSpacing: 16, mainAxisSpacing: 16,
                      ),
                      itemCount: decksInTopic.length,
                      itemBuilder: (context, i) {
                        return _buildDeckCard(decksInTopic[i]);
                      },
                    ),
                    const SizedBox(height: 24),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: const [
          Icon(Icons.inbox, size: 60, color: Colors.white24),
          SizedBox(height: 16),
          Text('No decks found. Click + to generate one!', style: TextStyle(color: Colors.white54, fontSize: 16)),
        ],
      ),
    );
  }

  Widget _buildDeckCard(Map<String, dynamic> deck) {
    bool isSystem = deck['is_system'] ?? false;
    List<dynamic> words = deck['words'] ?? [];

    return InkWell(
      onTap: () {
        List<Map<String, dynamic>> mappedWords = words.map((e) => Map<String, dynamic>.from(e)).toList();
        Navigator.push(context, MaterialPageRoute(builder: (_) => FlashcardScreen(reviewType: 'custom_deck', initialWords: mappedWords)));
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF1E1E1E),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: isSystem ? Colors.white10 : const Color(0xFF00B0FF).withOpacity(0.5)),
        ),
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: 3,
                  child: ClipRRect(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                    child: Container(
                      color: const Color(0xFF2A2A2A),
                      child: Icon(isSystem ? Icons.style : Icons.auto_awesome, color: isSystem ? Colors.white24 : const Color(0xFF00B0FF), size: 40),
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(deck['title'] ?? 'Untitled Deck', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                        const SizedBox(height: 4),
                        Text('${words.length} Cards', style: const TextStyle(color: Colors.white54, fontSize: 12)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            if (!isSystem)
              Positioned(
                top: -5, right: -5,
                child: IconButton(
                  icon: const Icon(Icons.delete, color: Colors.white54),
                  onPressed: () async {
                    bool confirm = await showDialog(context: context, builder: (_) => AlertDialog(backgroundColor: const Color(0xFF151515), title: const Text('Delete Deck?', style: TextStyle(color: Colors.white)), actions: [TextButton(onPressed: ()=>Navigator.pop(context, false), child: const Text('NO')), TextButton(onPressed: ()=>Navigator.pop(context, true), child: const Text('YES', style: TextStyle(color: Colors.red)))])) ?? false;
                    if (confirm) {
                      await FirestoreService().deleteFlashcardDeck(uid!, deck['id']);
                      _fetchAllDecks();
                    }
                  },
                ),
              )
          ],
        ),
      ),
    );
  }
}