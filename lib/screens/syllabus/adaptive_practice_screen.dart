import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:confetti/confetti.dart';
import 'dart:math';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:record/record.dart';
import 'package:path_provider/path_provider.dart';

import '../../services/firestore_service.dart';
import '../../widgets/neon_toast.dart';
import '../../widgets/neon_button.dart';

class AdaptivePracticeScreen extends StatefulWidget {
  final String topic;
  final List<Map<String, dynamic>> questions;
  final int moduleId;
  final String level;

  const AdaptivePracticeScreen({
    super.key,
    required this.topic,
    required this.questions,
    required this.moduleId,
    required this.level,
  });

  @override
  State<AdaptivePracticeScreen> createState() => _AdaptivePracticeScreenState();
}

// Enum quản lý chế độ trả lời cho câu hỏi speaking
enum SpeakingMode { microphone, typing }

class _AdaptivePracticeScreenState extends State<AdaptivePracticeScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  final String? uid = FirebaseAuth.instance.currentUser?.uid;

  int _currentIndex = 0;
  int _score = 0;
  bool _isFinished = false;

  final TextEditingController _textController = TextEditingController();
  late FlutterTts flutterTts;
  late ConfettiController _confettiController;

  // Ghi âm
  AudioRecorder? _audioRecorder;
  bool _isRecording = false;
  bool _isProcessingAI = false;
  String _spokenText = '';
  String? _recordingPath;

  // Chế độ fallback: mic hoặc gõ tay
  SpeakingMode _speakingMode = SpeakingMode.microphone;

  @override
  void initState() {
    super.initState();
    _confettiController = ConfettiController(duration: const Duration(seconds: 3));
    flutterTts = FlutterTts();
    _setupTts();
    // Khởi tạo recorder sau khi frame đầu tiên render xong
    WidgetsBinding.instance.addPostFrameCallback((_) => _initRecorder());
  }

  Future<void> _initRecorder() async {
    try {
      _audioRecorder = AudioRecorder();
    } catch (e) {
      debugPrint('INIT RECORDER ERROR: $e');
    }
  }

  void _setupTts() async {
    await flutterTts.setLanguage("en-US");
    await flutterTts.setSpeechRate(0.5);
  }

  void _speak(String text) async {
    await flutterTts.speak(text);
  }

  // ==============================================================
  // TOGGLE RECORDING — FIX WEB
  // Vấn đề gốc: trên Web, AudioRecorder.start() ném exception ngay
  // lập tức khi path='' vì package cố resolve nó như filesystem path
  // → catch block chạy và reset state trước khi UI kịp update
  // → trông như "không có phản ứng gì".
  //
  // Fix: setState TRƯỚC khi gọi bất kỳ async nào, dùng
  // addPostFrameCallback để init recorder tránh lỗi build-time,
  // và bắt exception từng bước riêng biệt.
  // ==============================================================
  Future<void> _toggleRecording() async {
    if (_isProcessingAI) return;
    if (_audioRecorder == null) {
      setState(() => _spokenText = 'Lỗi: Recorder chưa khởi tạo. Thử lại!');
      await _initRecorder();
      return;
    }

    flutterTts.stop().catchError((_) {});

    if (_isRecording) {
      // ---- DỪNG GHI ----
      // setState TRƯỚC để UI phản hồi ngay lập tức
      setState(() {
        _isRecording = false;
        _isProcessingAI = true;
        _spokenText = 'Đang gửi cho Whisper AI...';
      });

      String? path;
      try {
        path = await _audioRecorder!.stop();
      } catch (e) {
        debugPrint('STOP ERROR: $e');
        if (mounted) {
          setState(() {
            _isProcessingAI = false;
            _spokenText = 'Lỗi dừng ghi: $e';
          });
        }
        return;
      }

      final effectivePath = path ?? _recordingPath;
      if (effectivePath != null && effectivePath.isNotEmpty) {
        await _processAudioWithPython(effectivePath);
      } else {
        if (mounted) {
          setState(() {
            _isProcessingAI = false;
            _spokenText = 'Không tìm thấy file âm thanh. Thử lại!';
          });
        }
      }
    } else {
      // ---- BẮT ĐẦU GHI ----
      bool hasPerm = false;
      try {
        hasPerm = await _audioRecorder!.hasPermission();
      } catch (e) {
        if (mounted) setState(() => _spokenText = 'Lỗi kiểm tra quyền micro: $e');
        return;
      }

      if (!hasPerm) {
        if (mounted) {
          setState(() => _spokenText = 'Quyền Micro bị từ chối! Vào Settings để cấp quyền.');
        }
        return;
      }

      // FIX QUAN TRỌNG: setState TRƯỚC khi gọi start()
      // Nếu start() throw exception, UI đã ở trạng thái "đang thu âm"
      // rồi catch block mới reset về, user thấy được phản hồi.
      setState(() {
        _isRecording = true;
        _spokenText = 'Đang thu âm... Chạm lần nữa để gửi AI!';
        _recordingPath = null;
      });

      try {
        if (kIsWeb) {
          // Web: package record tự tạo Blob URL, không cần path.
          // Truyền path='' nhưng PHẢI đảm bảo RecordConfig đúng
          // encoder=opus để tạo WebM hợp lệ.
          await _audioRecorder!.start(
            const RecordConfig(
              encoder: AudioEncoder.opus,
              bitRate: 128000,
              sampleRate: 44100,
              numChannels: 1,
            ),
            path: '',
          );
        } else {
          final tempDir = await getTemporaryDirectory();
          final ts = DateTime.now().millisecondsSinceEpoch;
          final tempPath = '${tempDir.path}/rec_$ts.m4a';
          _recordingPath = tempPath;
          await _audioRecorder!.start(
            const RecordConfig(
              encoder: AudioEncoder.aacLc,
              bitRate: 128000,
              sampleRate: 44100,
              numChannels: 1,
            ),
            path: tempPath,
          );
        }
      } catch (e) {
        debugPrint('START RECORDING ERROR: $e');
        // Nếu start() lỗi, reset về trạng thái ban đầu
        if (mounted) {
          setState(() {
            _isRecording = false;
            _spokenText = 'Lỗi bắt đầu ghi âm: $e\nHãy thử chế độ Gõ phím bên dưới.';
          });
        }
      }
    }
  }

  // ==============================================================
  // GỬI FILE LÊN WHISPER
  // ==============================================================
  Future<void> _processAudioWithPython(String filePath) async {
    try {
      // Android Emulator dùng 10.0.2.2 | Web/iOS Sim dùng 127.0.0.1
      final uri = Uri.parse('http://10.0.2.2:8000/api/speech-to-text');
      var request = http.MultipartRequest('POST', uri);

      if (kIsWeb) {
        final blobResponse = await http.get(Uri.parse(filePath));
        request.files.add(http.MultipartFile.fromBytes(
          'audio_file', blobResponse.bodyBytes,
          filename: 'audio.webm',
        ));
      } else {
        request.files.add(await http.MultipartFile.fromPath('audio_file', filePath));
      }

      final streamedResponse = await request.send().timeout(
        const Duration(seconds: 30),
        onTimeout: () => throw Exception('Timeout 30s — kiểm tra backend'),
      );
      final responseData = await streamedResponse.stream.bytesToString();

      if (streamedResponse.statusCode == 200) {
        final json = jsonDecode(responseData);
        final transcribed = (json['text'] as String?)?.trim() ?? '';
        if (transcribed.isEmpty) {
          if (mounted) {
            setState(() {
              _isProcessingAI = false;
              _spokenText = 'Không nghe rõ. Thử lại!';
            });
          }
          return;
        }
        if (mounted) {
          setState(() {
            _spokenText = transcribed;
            _isProcessingAI = false;
          });
        }
        await _handleAnswer(transcribed);
      } else {
        throw Exception('Server lỗi ${streamedResponse.statusCode}');
      }
    } catch (e) {
      debugPrint('WHISPER ERROR: $e');
      if (mounted) {
        setState(() {
          _isProcessingAI = false;
          _spokenText = 'Lỗi AI: $e';
        });
      }
    }
  }

  // ==============================================================
  // CHẤM ĐIỂM
  // ==============================================================
  Future<void> _handleAnswer(String userAnswer) async {
    if (uid == null || !mounted) return;

    final currentQ = widget.questions[_currentIndex];
    final String correctAns = currentQ['answer']?.toString() ?? '';
    final String targetWord = currentQ['target_word'] ?? '';

    String cleanUser = userAnswer.toLowerCase().replaceAll(RegExp(r'[^\w\s]'), '').trim();
    String cleanCorrect = correctAns.toLowerCase().replaceAll(RegExp(r'[^\w\s]'), '').trim();

    bool isCorrect = (currentQ['type'] == 'speaking')
        ? cleanUser.contains(cleanCorrect)
        : cleanUser == cleanCorrect;

    if (isCorrect) {
      _score++;
      if (mounted) showNeonToast(context, 'Tuyệt vời! +10 XP', isSuccess: true);
      // TRUYỀN THÊM NGHĨA (correctAns) VÀO ĐÂY
      await _firestoreService.updateWordProgress(uid!, targetWord, 5, translation: correctAns);
    } else {
      if (mounted) showNeonToast(context, 'Sai rồi!\nBạn nói: "$userAnswer"\nĐáp án: "$correctAns"', isSuccess: false);
      // TRUYỀN THÊM NGHĨA (correctAns) VÀO ĐÂY
      await _firestoreService.updateWordProgress(uid!, targetWord, 1, translation: correctAns);
    }

    _textController.clear();
    if (!mounted) return;

    if (_currentIndex < widget.questions.length - 1) {
      setState(() {
        _currentIndex++;
        _spokenText = '';
        _speakingMode = SpeakingMode.microphone; // Reset về mic cho câu mới
      });
    } else {
      _finishTest();
    }
  }

  Future<void> _finishTest() async {
    if (mounted) setState(() => _isFinished = true);
    if (uid != null) {
      await _firestoreService.addXp(uid!, _score * 10);
      if (_score == widget.questions.length) {
        _confettiController.play();
        await _firestoreService.unlockNextModule(uid!, widget.level, widget.moduleId);
      }
    }
  }

  @override
  void dispose() {
    flutterTts.stop();
    _audioRecorder?.dispose();
    _textController.dispose();
    _confettiController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isFinished) return _buildResultScreen();
    final currentQ = widget.questions[_currentIndex];
    final String type = currentQ['type'];

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(widget.topic, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: LinearProgressIndicator(
            value: (_currentIndex + 1) / widget.questions.length,
            backgroundColor: Colors.white10,
            valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF00E676)),
          ),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Câu ${_currentIndex + 1} / ${widget.questions.length}',
                    style: const TextStyle(color: Color(0xFF00B0FF), fontWeight: FontWeight.bold, fontSize: 16),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),

                  // KHUNG CÂU HỎI
                  Container(
                    padding: const EdgeInsets.all(32),
                    decoration: BoxDecoration(
                      color: const Color(0xFF151515),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: Colors.white10),
                    ),
                    child: Column(children: [
                      if (type == 'listening_fill_blank') ...[
                        IconButton(
                          iconSize: 64, color: const Color(0xFF00E676),
                          icon: const Icon(Icons.volume_up_rounded),
                          onPressed: () => _speak(currentQ['audio_text']),
                        ),
                        const SizedBox(height: 16),
                      ],
                      Text(
                        currentQ['question'] ?? '',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 20, color: Colors.white, height: 1.5),
                      ),
                      if (type == 'speaking') ...[
                        const SizedBox(height: 24),
                        Text(
                          currentQ['target_word'] ?? '',
                          style: const TextStyle(fontSize: 36, fontWeight: FontWeight.bold, color: Color(0xFFD500F9)),
                        ),
                        const SizedBox(height: 12),
                        IconButton(
                          icon: const Icon(Icons.volume_up, color: Colors.white54, size: 32),
                          onPressed: () => _speak(currentQ['target_word'] ?? ''),
                        ),
                      ],
                    ]),
                  ),
                  const SizedBox(height: 40),

                  // KHUNG TRẢ LỜI
                  if (type == 'multiple_choice')
                    Wrap(
                      spacing: 16, runSpacing: 16, alignment: WrapAlignment.center,
                      children: (currentQ['options'] as List<dynamic>).map((opt) => SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF1E1E1E),
                            padding: const EdgeInsets.symmetric(vertical: 20),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: const BorderSide(color: Colors.white24),
                            ),
                          ),
                          onPressed: () => _handleAnswer(opt.toString()),
                          child: Text(opt.toString(), style: const TextStyle(color: Colors.white, fontSize: 16)),
                        ),
                      )).toList(),
                    )
                  else if (type == 'speaking')
                    _buildSpeakingInput(currentQ)
                  else
                    TextField(
                      controller: _textController,
                      onSubmitted: _handleAnswer,
                      style: const TextStyle(color: Colors.white, fontSize: 18),
                      textAlign: TextAlign.center,
                      decoration: InputDecoration(
                        hintText: 'Nhập đáp án...',
                        hintStyle: const TextStyle(color: Colors.white38),
                        fillColor: const Color(0xFF1E1E1E), filled: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ==============================================================
  // SPEAKING INPUT — có toggle Mic ↔ Gõ phím
  // ==============================================================
  Widget _buildSpeakingInput(Map<String, dynamic> currentQ) {
    return Column(children: [
      // Toggle chế độ Mic / Gõ phím
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _ModeChip(
            label: '🎤  Nói',
            selected: _speakingMode == SpeakingMode.microphone,
            onTap: () {
              if (_isRecording || _isProcessingAI) return;
              setState(() {
                _speakingMode = SpeakingMode.microphone;
                _spokenText = '';
              });
            },
          ),
          const SizedBox(width: 12),
          _ModeChip(
            label: '⌨️  Gõ phím',
            selected: _speakingMode == SpeakingMode.typing,
            onTap: () {
              if (_isRecording) {
                _audioRecorder?.stop().catchError((_) {});
                setState(() => _isRecording = false);
              }
              setState(() {
                _speakingMode = SpeakingMode.typing;
                _spokenText = '';
                _isProcessingAI = false;
              });
            },
          ),
        ],
      ),
      const SizedBox(height: 24),

      if (_speakingMode == SpeakingMode.microphone)
        _buildMicUI()
      else
        _buildTypingFallback(),
    ]);
  }

  Widget _buildMicUI() {
    return Column(children: [
      GestureDetector(
        onTap: _toggleRecording,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          width: 80, height: 80,
          decoration: BoxDecoration(
            color: _isProcessingAI
                ? Colors.grey.shade800
                : (_isRecording ? const Color(0xFFFF007F) : const Color(0xFF1E1E1E)),
            shape: BoxShape.circle,
            border: Border.all(
              color: _isProcessingAI
                  ? Colors.grey
                  : (_isRecording ? const Color(0xFFFF007F) : const Color(0xFFD500F9)),
              width: 3,
            ),
            boxShadow: _isRecording
                ? [BoxShadow(color: const Color(0xFFFF007F).withOpacity(0.5), blurRadius: 20, spreadRadius: 5)]
                : [],
          ),
          child: _isProcessingAI
              ? const Padding(
            padding: EdgeInsets.all(20),
            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
          )
              : Icon(_isRecording ? Icons.stop : Icons.mic, color: Colors.white, size: 40),
        ),
      ),
      const SizedBox(height: 12),
      Text(
        _isProcessingAI
            ? "Đang xử lý..."
            : (_isRecording ? "Đang thu âm... Chạm để gửi" : "Chạm để bắt đầu nói"),
        style: TextStyle(
          color: _isProcessingAI
              ? Colors.grey
              : (_isRecording ? const Color(0xFFFF007F) : Colors.white54),
          fontSize: 14,
        ),
      ),
      if (_spokenText.isNotEmpty) ...[
        const SizedBox(height: 16),
        Text(
          _isProcessingAI ? _spokenText : 'Whisper nghe được: "$_spokenText"',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: _isProcessingAI ? Colors.white38 : Colors.white,
            fontSize: 16, fontStyle: FontStyle.italic,
          ),
        ),
      ],
      // Gợi ý chuyển sang gõ phím nếu mic không hoạt động
      if (!_isRecording && !_isProcessingAI) ...[
        const SizedBox(height: 16),
        TextButton.icon(
          onPressed: () => setState(() {
            _speakingMode = SpeakingMode.typing;
            _spokenText = '';
          }),
          icon: const Icon(Icons.keyboard_alt_outlined, color: Colors.white38, size: 16),
          label: const Text(
            'Micro không hoạt động? Dùng bàn phím',
            style: TextStyle(color: Colors.white38, fontSize: 12),
          ),
        ),
      ],
    ]);
  }

  Widget _buildTypingFallback() {
    return Column(children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
          color: const Color(0xFFD500F9).withOpacity(0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFD500F9).withOpacity(0.3)),
        ),
        child: const Text(
          'Gõ từ hoặc cụm từ bạn muốn nói',
          style: TextStyle(color: Color(0xFFD500F9), fontSize: 13),
          textAlign: TextAlign.center,
        ),
      ),
      TextField(
        controller: _textController,
        autofocus: true,
        onSubmitted: (val) {
          if (val.trim().isNotEmpty) _handleAnswer(val.trim());
        },
        style: const TextStyle(color: Colors.white, fontSize: 18),
        textAlign: TextAlign.center,
        decoration: InputDecoration(
          hintText: 'Nhập đáp án bằng tiếng Anh...',
          hintStyle: const TextStyle(color: Colors.white38),
          fillColor: const Color(0xFF1E1E1E), filled: true,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
        ),
      ),
      const SizedBox(height: 16),
      SizedBox(
        width: double.infinity,
        child: ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFD500F9),
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
          onPressed: () {
            final val = _textController.text.trim();
            if (val.isNotEmpty) _handleAnswer(val);
          },
          child: const Text(
            'XÁC NHẬN',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
          ),
        ),
      ),
    ]);
  }

  Widget _buildResultScreen() {
    bool isPerfect = _score == widget.questions.length;
    Color mainColor = isPerfect ? const Color(0xFF00E676) : const Color(0xFFFF9100);

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: Stack(
        alignment: Alignment.center,
        children: [
          Center(
            child: Padding(
              padding: const EdgeInsets.all(32.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(isPerfect ? Icons.emoji_events : Icons.stars, color: mainColor, size: 120),
                  const SizedBox(height: 24),
                  Text(
                    isPerfect ? "XUẤT SẮC!" : "CỐ LÊN NHÉ!",
                    style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  Text("Điểm của bạn: $_score / ${widget.questions.length}",
                      style: const TextStyle(color: Colors.white, fontSize: 20)),
                  const SizedBox(height: 16),
                  Text(
                    isPerfect
                        ? "Bạn đã thuộc toàn bộ từ vựng và mở khóa chặng tiếp theo!"
                        : "Bạn cần đạt 100% số điểm để mở khóa bài học tiếp theo. Hãy ôn lại nhé!",
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70, fontSize: 16),
                  ),
                  const SizedBox(height: 40),
                  NeonButton(text: "QUAY LẠI LỘ TRÌNH", onPressed: () => Navigator.pop(context)),
                ],
              ),
            ),
          ),
          if (isPerfect)
            Align(
              alignment: Alignment.topCenter,
              child: ConfettiWidget(
                confettiController: _confettiController,
                blastDirection: pi / 2,
                maxBlastForce: 5, minBlastForce: 2,
                emissionFrequency: 0.05, numberOfParticles: 20, gravity: 0.1,
                colors: const [Colors.green, Colors.blue, Colors.pink, Colors.orange, Colors.purple],
              ),
            ),
        ],
      ),
    );
  }
}

// Widget chip toggle Mic / Gõ phím
class _ModeChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ModeChip({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFD500F9).withOpacity(0.15) : const Color(0xFF1E1E1E),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(
            color: selected ? const Color(0xFFD500F9) : Colors.white24,
            width: selected ? 2 : 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? const Color(0xFFD500F9) : Colors.white54,
            fontWeight: selected ? FontWeight.bold : FontWeight.normal,
            fontSize: 14,
          ),
        ),
      ),
    );
  }
}