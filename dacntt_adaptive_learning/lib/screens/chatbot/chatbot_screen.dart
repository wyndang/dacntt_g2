import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import '../../widgets/neon_toast.dart';

class ChatbotScreen extends StatefulWidget {
  const ChatbotScreen({super.key});

  @override
  State<ChatbotScreen> createState() => _ChatbotScreenState();
}

class _ChatbotScreenState extends State<ChatbotScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final List<Map<String, dynamic>> _messages = [];
  bool _isTyping = false;

  @override
  void initState() {
    super.initState();
    // Welcome message
    _messages.add({
      'sender': 'bot',
      'text': 'Hello! I am your AI English Tutor. \n\n- Ask me about a vocabulary word.\n- Ask me to explain a grammar rule.\n- Type a sentence for me to translate (English to Vietnamese or vice versa).\n\nHow can I help you today?'
    });
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    final user = FirebaseAuth.instance.currentUser;
    final userId = user?.uid ?? "anonymous_user";

    setState(() {
      _messages.add({'sender': 'user', 'text': text});
      _isTyping = true;
    });
    _messageController.clear();
    _scrollToBottom();

    try {
      final url = Uri.parse('http://127.0.0.1:8000/chat/'); // Change to 10.0.2.2 if on Android Emulator
      final response = await http.post(
        url,
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "user_id": userId,
          "message": text
        }),
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        setState(() {
          _messages.add({'sender': 'bot', 'text': data['response']});
          _isTyping = false;
        });
      } else {
        _showError("Server error. Please try again.");
      }
    } catch (e) {
      _showError("Connection failed. Check your network.");
    } finally {
      _scrollToBottom();
    }
  }

  void _showError(String error) {
    setState(() {
      _messages.add({'sender': 'bot', 'text': "⚠️ $error"});
      _isTyping = false;
    });
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent + 100,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('AI TUTOR', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.5)),
        actions: [
          IconButton(
            icon: const Icon(Icons.cleaning_services, color: Color(0xFF00B0FF)),
            onPressed: () {
              setState(() {
                _messages.clear();
                _messages.add({'sender': 'bot', 'text': 'Chat history cleared. What do you want to learn next?'});
              });
            },
            tooltip: 'Clear Chat',
          )
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.all(16),
                itemCount: _messages.length + (_isTyping ? 1 : 0),
                itemBuilder: (context, index) {
                  if (index == _messages.length && _isTyping) {
                    return _buildTypingIndicator();
                  }
                  final msg = _messages[index];
                  final isUser = msg['sender'] == 'user';
                  return _buildMessageBubble(msg['text'], isUser);
                },
              ),
            ),
            _buildInputArea(),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageBubble(String text, bool isUser) {
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.85),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isUser ? const Color(0xFF00B0FF).withOpacity(0.15) : const Color(0xFF1E1E1E),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(20),
            topRight: const Radius.circular(20),
            bottomLeft: Radius.circular(isUser ? 20 : 0), // Bo góc logic chat
            bottomRight: Radius.circular(isUser ? 0 : 20),
          ),
          border: Border.all(
            color: isUser ? const Color(0xFF00B0FF).withOpacity(0.5) : Colors.white10,
          ),
        ),
        child: isUser
            ? Text(text, style: const TextStyle(color: Colors.white, fontSize: 16, height: 1.4))
            : _parseBotMessage(text), // Trình phân tích UI cho AI Bot
      ),
    );
  }

  // HÀM TẠO UI THÔNG MINH CHO CÂU TRẢ LỜI CỦA AI
  // HÀM BÓC TÁCH GIAO DIỆN (UI PARSER) CHO CHATBOT
  Widget _parseBotMessage(String text) {
    List<Widget> spans = [];
    List<String> lines = text.split('\n');

    for (String line in lines) {
      line = line.trim();
      if (line.isEmpty) {
        spans.add(const SizedBox(height: 8));
        continue;
      }

      // 1. Nhận diện Tiêu đề: NẾU IN HOA TOÀN BỘ hoặc KẾT THÚC BẰNG ':' -> Màu Vàng
      bool isHeader = (line == line.toUpperCase() && line.length < 50) || line.endsWith(':');

      if (isHeader) {
        spans.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 12.0, top: 8.0),
            child: Text(
              line,
              style: const TextStyle(
                color: Color(0xFFFFD600), // Màu vàng nổi bật cho Tiêu đề
                fontSize: 16,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.0,
              ),
            ),
          ),
        );
      }
      // 2. Nhận diện Danh sách liệt kê / Ví dụ (-)
      else if (line.startsWith('-')) {
        String content = line.substring(1).trim();
        spans.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 12.0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 4.0, right: 12.0),
                  // Icon mũi tên nhỏ thay cho dấu gạch ngang
                  child: Icon(Icons.arrow_forward_ios, color: Color(0xFF00B0FF), size: 14),
                ),
                Expanded(
                  child: _buildRichText(content), // Xử lý chữ tiếng Anh trắng, tiếng Việt xám
                ),
              ],
            ),
          ),
        );
      }
      // 3. Chữ bình thường (Định nghĩa, mô tả)
      else {
        spans.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 12.0),
            child: _buildRichText(line),
          ),
        );
      }
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: spans);
  }

  // HÀM XỬ LÝ TEXT TRONG NGOẶC ĐƠN (DỊCH NGHĨA) DÀNH CHO CHATBOT
  Widget _buildRichText(String text) {
    // Thuật toán tách phần text nằm trong ngoặc đơn (...)
    final RegExp regex = RegExp(r'(\(.*?\))');
    final matches = regex.allMatches(text);

    // Nếu không có ngoặc đơn -> In màu trắng toàn bộ
    if (matches.isEmpty) {
      return Text(text, style: const TextStyle(color: Colors.white, fontSize: 16, height: 1.5));
    }

    List<TextSpan> textSpans = [];
    int lastMatchEnd = 0;

    for (final match in matches) {
      // Phần chữ Tiếng Anh (Ngoài ngoặc) -> Màu trắng tinh
      if (match.start > lastMatchEnd) {
        textSpans.add(TextSpan(
            text: text.substring(lastMatchEnd, match.start),
            style: const TextStyle(color: Colors.white)
        ));
      }
      // Phần Dịch Tiếng Việt (Trong ngoặc) -> Màu xám nhạt, in nghiêng
      textSpans.add(TextSpan(
          text: match.group(0),
          style: const TextStyle(color: Colors.white70, fontStyle: FontStyle.italic)
      ));
      lastMatchEnd = match.end;
    }

    if (lastMatchEnd < text.length) {
      textSpans.add(TextSpan(
          text: text.substring(lastMatchEnd),
          style: const TextStyle(color: Colors.white)
      ));
    }

    return RichText(
      text: TextSpan(
        style: const TextStyle(fontSize: 16, height: 1.5),
        children: textSpans,
      ),
    );
  }

  Widget _buildTypingIndicator() {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        decoration: BoxDecoration(
          color: const Color(0xFF1E1E1E),
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
            bottomRight: Radius.circular(20),
          ),
          border: Border.all(color: Colors.white10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: const [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF00B0FF)),
            ),
            SizedBox(width: 12),
            Text('AI is analyzing...', style: TextStyle(color: Colors.white54, fontSize: 14)),
          ],
        ),
      ),
    );
  }

  Widget _buildInputArea() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: const BoxDecoration(
        color: Color(0xFF151515),
        border: Border(top: BorderSide(color: Colors.white10)),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _messageController,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Type a word, grammar rule, or sentence...',
                hintStyle: const TextStyle(color: Colors.white38),
                filled: true,
                fillColor: const Color(0xFF1E1E1E),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              ),
              onSubmitted: (_) => _sendMessage(),
            ),
          ),
          const SizedBox(width: 12),
          GestureDetector(
            onTap: _isTyping ? null : _sendMessage,
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _isTyping ? Colors.grey : const Color(0xFF00B0FF),
                shape: BoxShape.circle,
                boxShadow: _isTyping ? [] : [BoxShadow(color: const Color(0xFF00B0FF).withOpacity(0.4), blurRadius: 12)],
              ),
              child: const Icon(Icons.send, color: Colors.white, size: 24),
            ),
          ),
        ],
      ),
    );
  }
}