import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/firestore_service.dart';
import 'neon_toast.dart';

class SaveWordDialog extends StatefulWidget {
  final Map<String, dynamic> wordData;
  const SaveWordDialog({super.key, required this.wordData});

  static void show(BuildContext context, Map<String, dynamic> wordData) {
    showDialog(context: context, builder: (_) => SaveWordDialog(wordData: wordData));
  }

  @override
  State<SaveWordDialog> createState() => _SaveWordDialogState();
}

class _SaveWordDialogState extends State<SaveWordDialog> {
  final uid = FirebaseAuth.instance.currentUser?.uid;
  List<String> _customTopics = [];
  String? _selectedTopic;
  bool _isCreatingNew = false;
  final TextEditingController _newTopicController = TextEditingController();
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadTopics();
  }

  Future<void> _loadTopics() async {
    if (uid != null) {
      _customTopics = await FirestoreService().getCustomTopics(uid!);
      if (_customTopics.isNotEmpty) _selectedTopic = _customTopics.first;
      setState(() => _isLoading = false);
    }
  }

  Future<void> _handleSave() async {
    if (uid == null) return;
    String finalTopic = '';

    if (_isCreatingNew) {
      finalTopic = _newTopicController.text.trim();
      if (finalTopic.isEmpty) {
        showNeonToast(context, 'Topic name cannot be empty', isSuccess: false);
        return;
      }
      await FirestoreService().addCustomTopic(uid!, finalTopic);
    } else {
      if (_selectedTopic == null) {
        showNeonToast(context, 'Please select or create a topic', isSuccess: false);
        return;
      }
      finalTopic = _selectedTopic!;
    }

    await FirestoreService().addMyFlashcard(uid!, {
      'word': widget.wordData['word'],
      'pronunciation': widget.wordData['pronunciation'] ?? '',
      'translation': widget.wordData['translation'] ?? widget.wordData['meaning'] ?? '',
      'topic': finalTopic,
    });

    if (mounted) {
      Navigator.pop(context);
      showNeonToast(context, 'Saved to $finalTopic!', isSuccess: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: const Color(0xFF151515),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: Color(0xFFD500F9))),
      title: const Text('SAVE TO MY FLASHCARDS', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
      content: _isLoading
          ? const SizedBox(height: 100, child: Center(child: CircularProgressIndicator(color: Color(0xFFD500F9))))
          : Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Word: ${widget.wordData['word']}', style: const TextStyle(color: Color(0xFFD500F9), fontWeight: FontWeight.bold, fontSize: 18)),
          const SizedBox(height: 16),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Select Topic:', style: TextStyle(color: Colors.white70)),
              TextButton(
                onPressed: () => setState(() => _isCreatingNew = !_isCreatingNew),
                child: Text(_isCreatingNew ? 'Choose Existing' : '+ Create New', style: const TextStyle(color: Color(0xFF00B0FF))),
              )
            ],
          ),
          const SizedBox(height: 8),

          if (_isCreatingNew || _customTopics.isEmpty)
            TextField(
              controller: _newTopicController,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Enter new topic name...',
                hintStyle: const TextStyle(color: Colors.white38),
                filled: true, fillColor: const Color(0xFF1E1E1E),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            )
          else
            DropdownButtonFormField<String>(
              dropdownColor: const Color(0xFF1E1E1E),
              value: _selectedTopic,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                filled: true, fillColor: const Color(0xFF1E1E1E),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
              items: _customTopics.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
              onChanged: (val) => setState(() => _selectedTopic = val),
            ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('CANCEL', style: TextStyle(color: Colors.white54))),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFD500F9), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
          onPressed: _isLoading ? null : _handleSave,
          child: const Text('SAVE', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }
}