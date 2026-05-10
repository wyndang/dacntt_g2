import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/firestore_service.dart';
import 'neon_toast.dart';

class SaveWordDialog extends StatefulWidget {
  final Map<String, dynamic> wordData;

  const SaveWordDialog({super.key, required this.wordData});

  @override
  State<SaveWordDialog> createState() => _SaveWordDialogState();
}

class _SaveWordDialogState extends State<SaveWordDialog> {
  final FirestoreService _firestoreService = FirestoreService();
  final String? uid = FirebaseAuth.instance.currentUser?.uid;

  bool _isLoading = true;
  List<String> _myTopics = [];

  String? _selectedTopic;
  Color _themeColor = const Color(0xFF00B0FF);

  bool _isCreatingNew = false;
  final TextEditingController _newTopicController = TextEditingController();

  final List<Map<String, dynamic>> _systemTopics = const [
    {'name': 'Emotions & States', 'color': Color(0xFFFF007F)},
    {'name': 'Appearance & Personality', 'color': Color(0xFFFF9100)},
    {'name': 'Daily Life', 'color': Color(0xFF00E676)},
    {'name': 'Work & Study', 'color': Color(0xFF00B0FF)},
    {'name': 'Tech & Science', 'color': Color(0xFFD500F9)},
    {'name': 'Arts & Entertainment', 'color': Color(0xFFFFD700)},
    {'name': 'Travel & Nature', 'color': Color(0xFF1DE9B6)},
    {'name': 'Society & Culture', 'color': Color(0xFF2979FF)},
    {'name': 'Action Verbs', 'color': Color(0xFFFF5252)},
    {'name': 'Idioms', 'color': Color(0xFFFFAB40)},
  ];

  @override
  void initState() {
    super.initState();
    _loadTopics();
  }

  Future<void> _loadTopics() async {
    if (uid != null) {
      final topics = await _firestoreService.getCustomTopics(uid!);
      if (mounted) {
        setState(() {
          _myTopics = topics;
          _selectedTopic = _systemTopics[0]['name'];
          _themeColor = _systemTopics[0]['color'];
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _saveWord() async {
    if (uid == null) return;
    String finalTopic = '';

    if (_isCreatingNew) {
      finalTopic = _newTopicController.text.trim();
      if (finalTopic.isEmpty) {
        showNeonToast(context, 'Vui lòng nhập tên chủ đề!', isSuccess: false);
        return;
      }
      await _firestoreService.addCustomTopic(uid!, finalTopic);
    } else {
      if (_selectedTopic == null) {
        showNeonToast(context, 'Vui lòng chọn một chủ đề!', isSuccess: false);
        return;
      }
      finalTopic = _selectedTopic!;
    }

    Map<String, dynamic> cardData = {
      'word': widget.wordData['en'] ?? '',
      'pronunciation': widget.wordData['phonetic'] ?? '',
      'translation': widget.wordData['vi'] ?? '',
      'example': widget.wordData['example'] ?? '',
      'topic': finalTopic,
    };

    await _firestoreService.addMyFlashcard(uid!, cardData);

    if (mounted) {
      Navigator.pop(context);
      showNeonToast(context, 'Đã lưu vào "$finalTopic"', isSuccess: true);
    }
  }

  Widget _buildTopicChip(String name, Color color) {
    bool isSelected = _selectedTopic == name && !_isCreatingNew;
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedTopic = name;
          _themeColor = color;
          _isCreatingNew = false;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.2) : const Color(0xFF1E1E1E),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isSelected ? color : Colors.white10, width: isSelected ? 2 : 1),
        ),
        child: Text(
            name,
            style: TextStyle(
                color: isSelected ? color : Colors.white70,
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal
            )
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    String word = widget.wordData['en'] ?? '';

    return Dialog( // Sử dụng Dialog gốc thay vì AlertDialog để dễ làm Responsive
      backgroundColor: Colors.transparent,
      child: Center( // Căn giữa màn hình
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500), // GIỚI HẠN CHIỀU RỘNG RESPONSIVE
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: const Color(0xFF151515),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: _themeColor, width: 2),
              boxShadow: [BoxShadow(color: _themeColor.withOpacity(0.1), blurRadius: 20)],
            ),
            child: _isLoading
                ? SizedBox(height: 200, child: Center(child: CircularProgressIndicator(color: _themeColor)))
                : SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.bookmark_add, color: _themeColor, size: 28),
                      const SizedBox(width: 12),
                      Expanded(child: Text('Lưu "$word"', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 20))),
                    ],
                  ),
                  const SizedBox(height: 24),
                  const Text('System Topics', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8, runSpacing: 10,
                    children: _systemTopics.map((t) => _buildTopicChip(t['name'], t['color'])).toList(),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Divider(color: Colors.white10),
                  ),
                  const Text('My Custom Topics', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  if (_myTopics.isEmpty)
                    const Text('Chưa có thư mục cá nhân nào.', style: TextStyle(color: Colors.white38, fontStyle: FontStyle.italic))
                  else
                    Wrap(
                      spacing: 8, runSpacing: 10,
                      children: _myTopics.map((t) => _buildTopicChip(t, const Color(0xFF00E676))).toList(),
                    ),
                  const SizedBox(height: 24),
                  GestureDetector(
                    onTap: () {
                      setState(() {
                        _isCreatingNew = true;
                        _selectedTopic = null;
                        _themeColor = const Color(0xFFD500F9);
                      });
                    },
                    child: Row(
                      children: [
                        Icon(_isCreatingNew ? Icons.radio_button_checked : Icons.add_circle_outline, color: _isCreatingNew ? _themeColor : Colors.white54),
                        const SizedBox(width: 8),
                        Text('Tạo thư mục mới', style: TextStyle(color: _isCreatingNew ? _themeColor : Colors.white54, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeInOut,
                    child: _isCreatingNew
                        ? Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: TextField(
                        controller: _newTopicController,
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          hintText: 'Nhập tên thư mục mới...',
                          hintStyle: const TextStyle(color: Colors.white38),
                          filled: true,
                          fillColor: const Color(0xFF1E1E1E),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: _themeColor, width: 2)),
                        ),
                      ),
                    )
                        : const SizedBox.shrink(),
                  ),
                  const SizedBox(height: 32),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('HỦY', style: TextStyle(color: Colors.white54)),
                      ),
                      const SizedBox(width: 12),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                            backgroundColor: _themeColor,
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))
                        ),
                        onPressed: _saveWord,
                        child: const Text('LƯU TỪ VỰNG', style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}