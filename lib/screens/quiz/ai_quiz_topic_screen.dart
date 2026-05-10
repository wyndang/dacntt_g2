import 'package:flutter/material.dart';
import '../../widgets/app_drawer.dart';
import 'ai_quiz_screen.dart';

class AiQuizTopicScreen extends StatelessWidget {
  const AiQuizTopicScreen({super.key});

  // BỘ TOPIC ĐÃ ĐƯỢC ĐỒNG BỘ HÓA VỚI FLASHCARD
  final List<Map<String, dynamic>> _topics = const [
    {'name': 'Emotions & States', 'icon': Icons.emoji_emotions, 'color': Color(0xFFFF007F)},
    {'name': 'Appearance & Personality', 'icon': Icons.face, 'color': Color(0xFFFF9100)},
    {'name': 'Daily Life', 'icon': Icons.coffee, 'color': Color(0xFF00E676)},
    {'name': 'Work & Study', 'icon': Icons.work, 'color': Color(0xFF00B0FF)},
    {'name': 'Tech & Science', 'icon': Icons.biotech, 'color': Color(0xFFD500F9)},
    {'name': 'Arts & Entertainment', 'icon': Icons.palette, 'color': Color(0xFFFFD700)},
    {'name': 'Travel & Nature', 'icon': Icons.landscape, 'color': Color(0xFF1DE9B6)},
    {'name': 'Society & Culture', 'icon': Icons.public, 'color': Color(0xFF2979FF)},
    {'name': 'Action Verbs', 'icon': Icons.directions_run, 'color': Color(0xFFFF5252)},
    {'name': 'Adjectives & Adverbs', 'icon': Icons.sort_by_alpha, 'color': Color(0xFF69F0AE)},
    {'name': 'Phrasal Verbs', 'icon': Icons.link, 'color': Color(0xFFE040FB)},
    {'name': 'Idioms', 'icon': Icons.chat_bubble_outline, 'color': Color(0xFFFFAB40)},
  ];

  void _navigateToQuiz(BuildContext context, String topic) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => AiQuizScreen(topic: topic)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: const AppDrawer(),
      appBar: AppBar(
        title: const Text('CHOOSE TOPIC', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 2)),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('AI Mixed Quiz', style: TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  const Text('Select a topic to generate custom questions, or challenge yourself with a random mix.', style: TextStyle(color: Colors.white54, fontSize: 16)),
                  const SizedBox(height: 32),

                  InkWell(
                    onTap: () => _navigateToQuiz(context, 'Random Mix'),
                    borderRadius: BorderRadius.circular(24),
                    child: Container(
                      height: 120,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFFF007F), Color(0xFFD500F9)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [BoxShadow(color: const Color(0xFFD500F9).withOpacity(0.4), blurRadius: 20)],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: const [
                          Icon(Icons.shuffle, color: Colors.white, size: 48),
                          SizedBox(width: 16),
                          Text('SURPRISE ME\n(Random Topic)', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),
                  const Text('Or Select a Category:', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 16),

                  LayoutBuilder(
                    builder: (context, constraints) {
                      int columns = constraints.maxWidth > 600 ? 3 : 2;
                      return GridView.builder(
                        physics: const NeverScrollableScrollPhysics(),
                        shrinkWrap: true,
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: columns,
                          crossAxisSpacing: 16,
                          mainAxisSpacing: 16,
                          childAspectRatio: 1.1, // CHỈNH LẠI TỶ LỆ TRÁNH OVERFLOW TEXT
                        ),
                        itemCount: _topics.length,
                        itemBuilder: (context, index) {
                          final topic = _topics[index];
                          return _buildTopicCard(context, topic['name'], topic['icon'], topic['color']);
                        },
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopicCard(BuildContext context, String title, IconData icon, Color color) {
    return InkWell(
      onTap: () => _navigateToQuiz(context, title),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF151515),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withOpacity(0.5), width: 2),
          gradient: LinearGradient(
            colors: [const Color(0xFF151515), color.withOpacity(0.2)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 36),
            const SizedBox(height: 12),
            Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)
            ),
          ],
        ),
      ),
    );
  }
}