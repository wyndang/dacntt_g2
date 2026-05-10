import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import '../../widgets/save_word_dialog.dart'; // IMPORT DIALOG VỪA TẠO

class SyllabusFlashcardScreen extends StatefulWidget {
  final String title;
  final List<dynamic> words;

  const SyllabusFlashcardScreen({super.key, required this.title, required this.words});

  @override
  State<SyllabusFlashcardScreen> createState() => _SyllabusFlashcardScreenState();
}

class _SyllabusFlashcardScreenState extends State<SyllabusFlashcardScreen> {
  final PageController _pageController = PageController();
  final FlutterTts flutterTts = FlutterTts();

  int _currentIndex = 0;
  bool _isFlipped = false;
  Set<int> _masteredIndexes = {};

  @override
  void initState() {
    super.initState();
    _initTts();
  }

  Future<void> _initTts() async {
    await flutterTts.setLanguage("en-US");
    await flutterTts.setSpeechRate(0.5);
  }

  Future<void> _speak(String text) async {
    if (text.isNotEmpty) await flutterTts.speak(text);
  }

  @override
  void dispose() {
    flutterTts.stop();
    _pageController.dispose();
    super.dispose();
  }

  void _flipCard() {
    setState(() {
      _isFlipped = !_isFlipped;
    });
  }

  void _markAsLearning() {
    setState(() {
      _masteredIndexes.remove(_currentIndex);
      _isFlipped = false;
    });
    if (_currentIndex < widget.words.length - 1) {
      _pageController.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
    }
  }

  void _markAsMastered() {
    setState(() {
      _masteredIndexes.add(_currentIndex);
      _isFlipped = false;
    });
    if (_currentIndex < widget.words.length - 1) {
      _pageController.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
    } else {
      if (_masteredIndexes.length == widget.words.length) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tuyệt vời! Bạn đã thuộc hết từ, hãy quay lại để Làm Test!'), backgroundColor: Colors.green),
        );
      }
    }
  }

  // GỌI CỬA SỔ LƯU TỪ VỰNG
  void _showSaveDialog(Map<String, dynamic> wordData) {
    showDialog(
      context: context,
      builder: (_) => SaveWordDialog(wordData: wordData),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.words.isEmpty) return const Scaffold(backgroundColor: Color(0xFF0A0A0A), body: Center(child: Text("Không có từ vựng.")));

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      appBar: AppBar(
        title: Text(widget.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: LinearProgressIndicator(
            value: _masteredIndexes.length / widget.words.length,
            backgroundColor: Colors.white10,
            valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF00E676)),
          ),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    'Đã thuộc: ${_masteredIndexes.length} / ${widget.words.length}',
                    style: const TextStyle(color: Color(0xFF00E676), fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    physics: const BouncingScrollPhysics(),
                    onPageChanged: (index) {
                      setState(() {
                        _currentIndex = index;
                        _isFlipped = false;
                      });
                    },
                    itemCount: widget.words.length,
                    itemBuilder: (context, index) {
                      final wordData = widget.words[index] as Map<String, dynamic>;
                      return GestureDetector(
                        onTap: _flipCard,
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 400),
                              curve: Curves.easeInOut,
                              child: TweenAnimationBuilder(
                                tween: Tween<double>(begin: 0, end: _isFlipped ? pi : 0),
                                duration: const Duration(milliseconds: 400),
                                builder: (context, value, child) {
                                  bool isFront = value < (pi / 2);
                                  return Transform(
                                    transform: Matrix4.identity()..setEntry(3, 2, 0.001)..rotateY(value),
                                    alignment: Alignment.center,
                                    child: isFront
                                        ? _buildFrontCard(wordData)
                                        : Transform(
                                      transform: Matrix4.identity()..rotateY(pi),
                                      alignment: Alignment.center,
                                      child: _buildBackCard(wordData),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      GestureDetector(
                        onTap: _markAsLearning,
                        child: Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(color: Colors.white10, shape: BoxShape.circle, border: Border.all(color: Colors.redAccent, width: 2)),
                          child: const Icon(Icons.close, color: Colors.redAccent, size: 40),
                        ),
                      ),
                      const Text("Chạm thẻ\nđể lật", textAlign: TextAlign.center, style: TextStyle(color: Colors.white54, fontSize: 14)),
                      GestureDetector(
                        onTap: _markAsMastered,
                        child: Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(color: Colors.white10, shape: BoxShape.circle, border: Border.all(color: const Color(0xFF00E676), width: 2)),
                          child: const Icon(Icons.check, color: Color(0xFF00E676), size: 40),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFrontCard(Map<String, dynamic> data) {
    String englishWord = data['en'] ?? '';
    return Stack(
      children: [
        Container(
          width: double.infinity,
          height: double.infinity,
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color: const Color(0xFF151515),
            borderRadius: BorderRadius.circular(32),
            border: Border.all(color: const Color(0xFF00B0FF).withOpacity(0.5), width: 2),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(iconSize: 56, color: const Color(0xFF00B0FF), icon: const Icon(Icons.volume_up_rounded), onPressed: () => _speak(englishWord)),
              const SizedBox(height: 16),
              Text(englishWord, style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
              const SizedBox(height: 16),
              if (data['phonetic'] != null && data['phonetic'].toString().isNotEmpty)
                Text(data['phonetic'], style: const TextStyle(color: Color(0xFF00B0FF), fontSize: 22, fontStyle: FontStyle.italic), textAlign: TextAlign.center),
            ],
          ),
        ),
        // NÚT LƯU TỪ Ở MẶT TRƯỚC
        Positioned(
          top: 16, right: 16,
          child: IconButton(
            icon: const Icon(Icons.bookmark_add, color: Color(0xFF00B0FF), size: 32),
            tooltip: 'Lưu từ vựng',
            onPressed: () => _showSaveDialog(data),
          ),
        )
      ],
    );
  }

  Widget _buildBackCard(Map<String, dynamic> data) {
    return Stack(
      children: [
        Container(
          width: double.infinity,
          height: double.infinity,
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color: const Color(0xFF151515),
            borderRadius: BorderRadius.circular(32),
            border: Border.all(color: const Color(0xFF00E676).withOpacity(0.5), width: 2),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(data['en'] ?? '', style: const TextStyle(color: Color(0xFF00E676), fontSize: 24, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
              const SizedBox(height: 16),
              Text(data['vi'] ?? '', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w500), textAlign: TextAlign.center),
              const SizedBox(height: 24),
              // HIỂN THỊ CÂU VÍ DỤ NẾU CÓ
              if (data['example'] != null && data['example'].toString().trim().isNotEmpty) ...[
                const Divider(color: Colors.white24),
                const SizedBox(height: 16),
                const Icon(Icons.format_quote, color: Colors.white38, size: 24),
                const SizedBox(height: 8),
                Text('"${data['example']}"', style: const TextStyle(color: Colors.white70, fontSize: 16, fontStyle: FontStyle.italic, height: 1.5), textAlign: TextAlign.center),
              ]
            ],
          ),
        ),
        // NÚT LƯU TỪ Ở MẶT SAU
        Positioned(
          top: 16, right: 16,
          child: IconButton(
            icon: const Icon(Icons.bookmark_add, color: Color(0xFF00E676), size: 32),
            tooltip: 'Lưu từ vựng',
            onPressed: () => _showSaveDialog(data),
          ),
        )
      ],
    );
  }
}