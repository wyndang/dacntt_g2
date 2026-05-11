import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import '../../widgets/neon_toast.dart';
import '../../services/firestore_service.dart';
import '../dashboard/dashboard_screen.dart';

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

  // BIẾN LƯU TRỮ LƯỢT DÙNG AI
  int _aiEnergy = 10;

  @override
  void initState() {
    super.initState();
    _loadAiEnergy();

    // Welcome message
    _messages.add({
      'sender': 'bot',
      'text': 'Hello! I am your AI English Tutor. \n\n- Ask me about a vocabulary word.\n- Ask me to explain a grammar rule.\n- Type a sentence for me to translate (English to Vietnamese or vice versa).\n\nHow can I help you today?'
    });
  }

  Future<void> _loadAiEnergy() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      final doc = await FirestoreService().getUserProfile(user.uid);
      if (doc.exists && doc.data() != null) {
        final data = doc.data() as Map<String, dynamic>;
        String todayStr = DateTime.now().toIso8601String().split('T')[0];

        Map<String, dynamic> quota = data['ai_quota'] != null
            ? Map<String, dynamic>.from(data['ai_quota'])
            : {};

        String lastDate = quota['last_date'] ?? '';
        bool isVip = data['is_vip'] ?? false;
        int maxLimit = isVip ? 10 : 3;

        int remaining = quota['remaining'] ?? maxLimit;

        if (lastDate != todayStr) {
          remaining = maxLimit; // Reset về chuẩn VIP hoặc Thường
        }

        if (mounted) {
          setState(() {
            _aiEnergy = remaining;
          });
        }
      }
    } catch (e) {
      print("Lỗi load AI Energy: $e");
    }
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

    if (user != null) {
      bool canUseAI = await FirestoreService().checkAndConsumeAiQuota(user.uid);

      if (!canUseAI) {
        setState(() {
          _messages.add({
            'sender': 'bot',
            'text': '⚠️ Hệ thống: Bạn đã sử dụng hết 10 lượt hỏi AI Tutor trong ngày hôm nay. Vui lòng quay lại vào ngày mai để tiếp tục nhé!'
          });
          _isTyping = false;
        });
        _scrollToBottom();
        return;
      } else {
        setState(() {
          _aiEnergy--;
        });
      }
    }

    try {
      final url = Uri.parse('http://127.0.0.1:8000/chat/');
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
      backgroundColor: const Color(0xFF0A0A0A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF151515),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () {
            Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const DashboardScreen()));
          },
        ),
        title: Row(
          children: const [
            Icon(Icons.smart_toy, color: Color(0xFFD500F9), size: 24),
            SizedBox(width: 8),
            Text('AI TUTOR', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.5, color: Colors.white, fontSize: 18)),
          ],
        ),
        actions: [
          // NĂNG LƯỢNG AI - MÀU VÀNG GOLD NỔI BẬT
          Center(
            child: Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFFFD600).withOpacity(0.15),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFFFD600)),
                boxShadow: [BoxShadow(color: const Color(0xFFFFD600).withOpacity(0.2), blurRadius: 8)],
              ),
              child: Row(
                children: [
                  const Icon(Icons.bolt, color: Color(0xFFFFD600), size: 18),
                  const SizedBox(width: 4),
                  Text('$_aiEnergy/10', style: const TextStyle(color: Color(0xFFFFD600), fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.cleaning_services, color: Colors.white54),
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
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: Column(
              children: [
                Expanded(
                  child: Container(
                    decoration: const BoxDecoration(
                      image: DecorationImage(
                        image: AssetImage('assets/chat_bg.png'), // BẠN CÓ THỂ THÊM ẢNH NỀN MỜ VÀO ĐÂY NẾU MUỐN
                        fit: BoxFit.cover,
                        opacity: 0.05,
                      ),
                    ),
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
                ),
                _buildInputArea(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMessageBubble(String text, bool isUser) {
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 20),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.85),
        padding: const EdgeInsets.all(18),
        decoration: isUser
            ? BoxDecoration( // GIAO DIỆN USER: GRADIENT XANH -> TÍM
          gradient: const LinearGradient(
            colors: [Color(0xFF00B0FF), Color(0xFFD500F9)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
            bottomLeft: Radius.circular(20),
            bottomRight: Radius.circular(4),
          ),
          boxShadow: [BoxShadow(color: const Color(0xFFD500F9).withOpacity(0.3), blurRadius: 12, offset: const Offset(0, 4))],
        )
            : BoxDecoration( // GIAO DIỆN AI: ĐEN XÁM KÈM VIỀN TÍM NEON
          color: const Color(0xFF151515),
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
            bottomLeft: Radius.circular(4),
            bottomRight: Radius.circular(20),
          ),
          border: Border.all(color: const Color(0xFFD500F9).withOpacity(0.5), width: 1.5),
          boxShadow: [BoxShadow(color: const Color(0xFFD500F9).withOpacity(0.1), blurRadius: 10)],
        ),
        child: isUser
            ? Text(text, style: const TextStyle(color: Colors.white, fontSize: 16, height: 1.5, fontWeight: FontWeight.w500))
            : _parseBotMessage(text),
      ),
    );
  }

  Widget _parseBotMessage(String text) {
    List<Widget> spans = [];
    List<String> lines = text.split('\n');

    for (String line in lines) {
      line = line.trim();
      if (line.isEmpty) {
        spans.add(const SizedBox(height: 8));
        continue;
      }

      bool isHeader = (line == line.toUpperCase() && line.length < 50) || line.endsWith(':');

      if (isHeader) {
        spans.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 12.0, top: 8.0),
            child: Text(
              line,
              style: const TextStyle(
                color: Color(0xFFFF007F), // MÀU HỒNG NEON CHO TIÊU ĐỀ
                fontSize: 16,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.2,
              ),
            ),
          ),
        );
      }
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
                  child: Icon(Icons.check_circle, color: Color(0xFF00E676), size: 16), // ĐỔI ICON DẤU TRÒN XANH LÁ
                ),
                Expanded(
                  child: _buildRichText(content),
                ),
              ],
            ),
          ),
        );
      }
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

  Widget _buildRichText(String text) {
    final RegExp regex = RegExp(r'(\(.*?\))');
    final matches = regex.allMatches(text);

    if (matches.isEmpty) {
      return Text(text, style: const TextStyle(color: Colors.white, fontSize: 16, height: 1.6));
    }

    List<TextSpan> textSpans = [];
    int lastMatchEnd = 0;

    for (final match in matches) {
      if (match.start > lastMatchEnd) {
        textSpans.add(TextSpan(
            text: text.substring(lastMatchEnd, match.start),
            style: const TextStyle(color: Colors.white, height: 1.6)
        ));
      }
      textSpans.add(TextSpan(
          text: match.group(0),
          style: const TextStyle(color: Color(0xFF00B0FF), fontStyle: FontStyle.italic) // CHỮ TRONG NGOẶC MÀU XANH DƯƠNG
      ));
      lastMatchEnd = match.end;
    }

    if (lastMatchEnd < text.length) {
      textSpans.add(TextSpan(
          text: text.substring(lastMatchEnd),
          style: const TextStyle(color: Colors.white, height: 1.6)
      ));
    }

    return RichText(
      text: TextSpan(
        style: const TextStyle(fontSize: 16),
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
          color: const Color(0xFF151515),
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
            bottomRight: Radius.circular(20),
            bottomLeft: Radius.circular(4),
          ),
          border: Border.all(color: const Color(0xFFD500F9).withOpacity(0.5)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: const [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFD500F9)),
            ),
            SizedBox(width: 12),
            Text('AI is thinking...', style: TextStyle(color: Color(0xFFD500F9), fontSize: 14, fontWeight: FontWeight.w500, fontStyle: FontStyle.italic)),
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
              style: const TextStyle(color: Colors.white, fontSize: 16),
              decoration: InputDecoration(
                hintText: 'Ask me anything...',
                hintStyle: const TextStyle(color: Colors.white38),
                filled: true,
                fillColor: const Color(0xFF1E1E1E),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: BorderSide.none),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: const BorderSide(color: Color(0xFFD500F9), width: 1.5)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              ),
              onSubmitted: (_) => _sendMessage(),
            ),
          ),
          const SizedBox(width: 12),
          GestureDetector(
            onTap: _isTyping ? null : _sendMessage,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: _isTyping
                    ? const LinearGradient(colors: [Colors.grey, Colors.grey])
                    : const LinearGradient(colors: [Color(0xFFFF007F), Color(0xFFD500F9)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                shape: BoxShape.circle,
                boxShadow: _isTyping ? [] : [BoxShadow(color: const Color(0xFFFF007F).withOpacity(0.4), blurRadius: 12, offset: const Offset(0, 4))],
              ),
              child: const Icon(Icons.send_rounded, color: Colors.white, size: 24),
            ),
          ),
        ],
      ),
    );
  }
}