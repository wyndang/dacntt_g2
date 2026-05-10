import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../services/firestore_service.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/neon_toast.dart';
import 'my_flashcard_list_screen.dart';

class MyFlashcardTopicScreen extends StatefulWidget {
  const MyFlashcardTopicScreen({super.key});

  @override
  State<MyFlashcardTopicScreen> createState() => _MyFlashcardTopicScreenState();
}

class _MyFlashcardTopicScreenState extends State<MyFlashcardTopicScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final String? uid = FirebaseAuth.instance.currentUser?.uid;

  List<String> _myTopics = [];
  bool _isLoading = true;

  final List<Map<String, dynamic>> _systemTopics = const [
    {'name': 'Emotions & States', 'icon': Icons.emoji_emotions, 'color': Color(0xFFFF007F)},
    {'name': 'Appearance & Personality', 'icon': Icons.face, 'color': Color(0xFFFF9100)},
    {'name': 'Daily Life', 'icon': Icons.coffee, 'color': Color(0xFF00E676)},
    {'name': 'Work & Study', 'icon': Icons.work, 'color': Color(0xFF00B0FF)},
    {'name': 'Tech & Science', 'icon': Icons.biotech, 'color': Color(0xFFD500F9)},
    {'name': 'Arts & Entertainment', 'icon': Icons.palette, 'color': Color(0xFFFFD700)},
    {'name': 'Travel & Nature', 'icon': Icons.landscape, 'color': Color(0xFF1DE9B6)},
    {'name': 'Society & Culture', 'icon': Icons.public, 'color': Color(0xFF2979FF)},
    {'name': 'Action Verbs', 'icon': Icons.directions_run, 'color': Color(0xFFFF5252)},
    {'name': 'Idioms', 'icon': Icons.chat_bubble_outline, 'color': Color(0xFFFFAB40)},
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadMyTopics();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadMyTopics() async {
    if (uid != null) {
      final topics = await FirestoreService().getCustomTopics(uid!);
      setState(() {
        _myTopics = topics;
        _isLoading = false;
      });
    }
  }

  Future<void> _createNewTopic() async {
    final TextEditingController topicController = TextEditingController();
    String? newTopic = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xFF151515),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: Color(0xFF00E676))),
          title: const Text('CREATE NEW TOPIC', style: TextStyle(color: Colors.white)),
          content: TextField(
            controller: topicController,
            style: const TextStyle(color: Colors.white),
            decoration: const InputDecoration(hintText: 'E.g. IELTS Reading...', hintStyle: TextStyle(color: Colors.white38)),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('CANCEL', style: TextStyle(color: Colors.white54))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF00E676)),
              onPressed: () => Navigator.pop(ctx, topicController.text.trim()),
              child: const Text('CREATE', style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold)),
            ),
          ],
        )
    );

    if (newTopic != null && newTopic.isNotEmpty) {
      await FirestoreService().addCustomTopic(uid!, newTopic);
      showNeonToast(context, 'Topic Created!', isSuccess: true);
      _loadMyTopics();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      drawer: const AppDrawer(),
      appBar: AppBar(
        title: const Text('MY FLASHCARDS', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 2)),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: const Color(0xFFD500F9),
          labelColor: const Color(0xFFD500F9),
          unselectedLabelColor: Colors.white54,
          tabs: const [
            Tab(icon: Icon(Icons.category), text: 'System Topics'),
            Tab(icon: Icon(Icons.folder_special), text: 'My Topics'),
          ],
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: TabBarView(
              controller: _tabController,
              children: [
                // TAB 1: SYSTEM TOPICS
                _buildSystemTopics(),

                // TAB 2: MY TOPICS
                _buildMyTopics(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSystemTopics() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Predefined Collections', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          const Text('Save words into these default categories.', style: TextStyle(color: Colors.white54, fontSize: 16)),
          const SizedBox(height: 24),
          GridView.builder(
            physics: const NeverScrollableScrollPhysics(),
            shrinkWrap: true,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: MediaQuery.of(context).size.width > 600 ? 3 : 2,
              crossAxisSpacing: 16, mainAxisSpacing: 16, childAspectRatio: 0.85,
            ),
            itemCount: _systemTopics.length,
            itemBuilder: (context, index) {
              final topic = _systemTopics[index];
              return _buildTopicCard(topic['name'], topic['icon'], topic['color']);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildMyTopics() {
    if (_isLoading) return const Center(child: CircularProgressIndicator(color: Color(0xFFD500F9)));

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(child: Text('Custom Collections', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold))),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF00E676)),
                icon: const Icon(Icons.add, color: Colors.black87),
                label: const Text('NEW TOPIC', style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold)),
                onPressed: _createNewTopic,
              )
            ],
          ),
          const SizedBox(height: 8),
          const Text('Create your own topics and add custom flashcards.', style: TextStyle(color: Colors.white54, fontSize: 16)),
          const SizedBox(height: 24),

          if (_myTopics.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.only(top: 40.0),
                child: Column(
                  children: [
                    const Icon(Icons.folder_off, size: 80, color: Colors.white24),
                    const SizedBox(height: 16),
                    const Text('You haven\'t created any topics yet.', style: TextStyle(color: Colors.white54)),
                  ],
                ),
              ),
            )
          else
            GridView.builder(
              physics: const NeverScrollableScrollPhysics(),
              shrinkWrap: true,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: MediaQuery.of(context).size.width > 600 ? 3 : 2,
                crossAxisSpacing: 16, mainAxisSpacing: 16, childAspectRatio: 0.85,
              ),
              itemCount: _myTopics.length,
              itemBuilder: (context, index) {
                return _buildTopicCard(_myTopics[index], Icons.folder_special, const Color(0xFF00E676));
              },
            ),
        ],
      ),
    );
  }

  Widget _buildTopicCard(String title, IconData icon, Color color) {
    return InkWell(
      onTap: () {
        Navigator.push(context, MaterialPageRoute(builder: (_) => MyFlashcardListScreen(topic: title, neonColor: color)));
      },
      borderRadius: BorderRadius.circular(20),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF151515),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withOpacity(0.5), width: 2),
          gradient: LinearGradient(
            colors: [const Color(0xFF151515), color.withOpacity(0.2)],
            begin: Alignment.topCenter, end: Alignment.bottomCenter,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 48),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8.0),
              child: Text(title, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold), maxLines: 2, overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
      ),
    );
  }
}