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
import 'dart:async';
import 'dart:js_interop';
import 'package:web/web.dart' as web;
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

  // Mobile recording
  AudioRecorder? _audioRecorder;
  bool _isRecording = false;
  bool _isProcessingAI = false;
  String _spokenText = '';
  String? _recordingPath;
  SpeakingMode _speakingMode = SpeakingMode.microphone;
  StreamSubscription<Amplitude>? _amplitudeSub;
  Timer? _silenceTimer;
  bool _hasSpoken = false;

  // Web Speech API
  web.SpeechRecognition? _speechRecognition;
  bool _webSpeechAvailable = false;

  @override
  void initState() {
    super.initState();
    _confettiController = ConfettiController(duration: const Duration(seconds: 3));
    flutterTts = FlutterTts();
    _setupTts();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (kIsWeb) {
        _initWebSpeech();
      } else {
        _initRecorder();
      }
    });
  }

  // ════════════════════════════════════════════════════════
  // WEB SPEECH API — Chrome built-in, không cần backend
  // ════════════════════════════════════════════════════════
  void _initWebSpeech() {
    try {
      _speechRecognition = web.SpeechRecognition();
      _speechRecognition!.lang = 'en-US';
      _speechRecognition!.continuous = false;
      _speechRecognition!.interimResults = false;
      _speechRecognition!.maxAlternatives = 1;

      _speechRecognition!.onresult = (web.SpeechRecognitionEvent event) {
        try {
          final results = event.results;
          if (results.length > 0) {
            final firstResult = results.item(0);
            if (firstResult != null && firstResult.length > 0) {
              final alternative = firstResult.item(0);
              if (alternative != null) {
                final transcript = alternative.transcript.trim();
                debugPrint('Web Speech kết quả: $transcript');
                if (mounted && transcript.isNotEmpty) {
                  setState(() {
                    _spokenText = transcript;
                    _isRecording = false;
                    _isProcessingAI = false;
                  });
                  _handleAnswer(transcript);
                }
              }
            }
          }
        } catch (e) {
          debugPrint('Parse speech result lỗi: $e');
          if (mounted) setState(() {
            _isRecording = false;
            _isProcessingAI = false;
            _spokenText = 'Lỗi xử lý kết quả. Thử lại!';
          });
        }
      }.toJS;

      _speechRecognition!.onerror = (web.SpeechRecognitionErrorEvent event) {
        debugPrint('Web Speech lỗi: ${event.error}');
        if (mounted) setState(() {
          _isRecording = false;
          _isProcessingAI = false;
          _spokenText = 'Lỗi micro: ${event.error}. Dùng Gõ phím nhé!';
        });
      }.toJS;

      _speechRecognition!.onend = (web.Event _) {
        debugPrint('Web Speech kết thúc');
        if (mounted && _isRecording) {
          setState(() {
            _isRecording = false;
            _isProcessingAI = false;
          });
        }
      }.toJS;

      _webSpeechAvailable = true;
      debugPrint('✅ Web Speech API sẵn sàng');
    } catch (e) {
      _webSpeechAvailable = false;
      debugPrint('❌ Web Speech API không khả dụng: $e');
    }
  }

  // ════════════════════════════════════════════════════════
  // MOBILE RECORDER
  // ════════════════════════════════════════════════════════
  Future<void> _initRecorder() async {
    try {
      _audioRecorder = AudioRecorder();
    } catch (e) {
      debugPrint('INIT RECORDER ERROR: $e');
    }
  }

  void _setupTts() async {
    await flutterTts.setLanguage('en-US');
    await flutterTts.setSpeechRate(0.5);
  }

  void _speak(String text) async {
    await flutterTts.speak(text);
  }

  // ════════════════════════════════════════════════════════
  // TOGGLE RECORDING
  // ════════════════════════════════════════════════════════
  Future<void> _toggleRecording() async {
    if (_isProcessingAI) return;
    flutterTts.stop().catchError((_) {});

    // ── WEB: dùng Web Speech API ──────────────────────────
    if (kIsWeb) {
      if (!_webSpeechAvailable || _speechRecognition == null) {
        setState(() {
          _spokenText = 'Trình duyệt không hỗ trợ nhận dạng giọng nói. Dùng Gõ phím!';
          _speakingMode = SpeakingMode.typing;
        });
        return;
      }

      if (_isRecording) {
        // Dừng nghe
        try {
          _speechRecognition!.stop();
        } catch (e) {
          debugPrint('Stop speech error: $e');
        }
        setState(() => _isRecording = false);
      } else {
        // Bắt đầu nghe
        setState(() {
          _isRecording = true;
          _spokenText = '🎤 Đang nghe... Hãy nói to và rõ tiếng Anh!';
        });
        try {
          _speechRecognition!.start();
        } catch (e) {
          debugPrint('Start speech error: $e');
          if (mounted) setState(() {
            _isRecording = false;
            _spokenText = 'Lỗi khởi động micro: $e. Thử Gõ phím!';
            _speakingMode = SpeakingMode.typing;
          });
        }
      }
      return;
    }

    // ── MOBILE: dùng AudioRecorder + Groq API ────────────
    if (_audioRecorder == null) {
      setState(() => _spokenText = 'Recorder chưa sẵn sàng. Thử lại!');
      await _initRecorder();
      return;
    }

    if (_isRecording) {
      _amplitudeSub?.cancel();
      _silenceTimer?.cancel();
      setState(() {
        _isRecording = false;
        _isProcessingAI = true;
        _spokenText = 'Đang gửi lên AI...';
      });

      String? path;
      try {
        path = await _audioRecorder!.stop();
      } catch (e) {
        if (mounted) setState(() {
          _isProcessingAI = false;
          _spokenText = 'Lỗi dừng ghi: $e';
        });
        return;
      }

      final effectivePath = path ?? _recordingPath;
      if (effectivePath != null && effectivePath.isNotEmpty) {
        await _processAudioWithGroq(effectivePath);
      } else {
        setState(() {
          _isProcessingAI = false;
          _spokenText = 'Không có audio. Thử lại!';
        });
      }
    } else {
      bool hasPerm = false;
      try {
        hasPerm = await _audioRecorder!.hasPermission();
      } catch (e) {
        setState(() => _spokenText = 'Lỗi quyền micro: $e');
        return;
      }

      if (!hasPerm) {
        setState(() => _spokenText = 'Quyền Micro bị từ chối! Vào Settings để cấp quyền.');
        return;
      }

      setState(() {
        _isRecording = true;
        _spokenText = 'Đang thu âm... Hãy đọc đáp án!';
        _recordingPath = null;
        _hasSpoken = false;
      });

      await Future.delayed(Duration.zero);

      try {
        final tempDir = await getTemporaryDirectory();
        final tempPath = '${tempDir.path}/rec_${DateTime.now().millisecondsSinceEpoch}.m4a';
        _recordingPath = tempPath;
        await _audioRecorder!.start(
          const RecordConfig(encoder: AudioEncoder.aacLc),
          path: tempPath,
        );

        _amplitudeSub?.cancel();
        _amplitudeSub = _audioRecorder!
            .onAmplitudeChanged(const Duration(milliseconds: 200))
            .listen((amp) {
          if (amp.current > -40.0) {
            _hasSpoken = true;
            _silenceTimer?.cancel();
          } else if (_hasSpoken) {
            if (_silenceTimer == null || !_silenceTimer!.isActive) {
              _silenceTimer = Timer(const Duration(milliseconds: 1500), () {
                if (_isRecording) _toggleRecording();
              });
            }
          }
        });
      } catch (e) {
        debugPrint('START RECORDING ERROR: $e');
        if (mounted) setState(() {
          _isRecording = false;
          _spokenText = 'Lỗi ghi âm: $e';
        });
      }
    }
  }

  // ════════════════════════════════════════════════════════
  // GROQ API — chỉ dùng cho mobile
  // ════════════════════════════════════════════════════════
  Future<void> _processAudioWithGroq(String filePath) async {
    try {
      final uri = Uri.parse('http://10.0.2.2:8000/api/speech-to-text');
      var request = http.MultipartRequest('POST', uri);
      request.files.add(await http.MultipartFile.fromPath('audio_file', filePath));

      final response = await request.send().timeout(const Duration(seconds: 30));
      final data = jsonDecode(await response.stream.bytesToString());
      final text = (data['text'] as String?)?.trim() ?? '';

      if (text.isEmpty) {
        if (mounted) setState(() {
          _isProcessingAI = false;
          _spokenText = 'Không nghe rõ. Thử lại hoặc dùng Gõ phím!';
        });
        return;
      }

      if (mounted) setState(() {
        _spokenText = text;
        _isProcessingAI = false;
      });
      await _handleAnswer(text);
    } catch (e) {
      debugPrint('GROQ ERROR: $e');
      if (mounted) setState(() {
        _isProcessingAI = false;
        _spokenText = 'Lỗi kết nối server: $e';
      });
    }
  }

  // ════════════════════════════════════════════════════════
  // CHẤM ĐIỂM
  // ════════════════════════════════════════════════════════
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
      await _firestoreService.updateWordProgress(uid!, targetWord, 5, translation: correctAns);
    } else {
      if (mounted) showNeonToast(
        context,
        'Sai rồi!\nBạn nói: "$userAnswer"\nĐáp án: "$correctAns"',
        isSuccess: false,
      );
      await _firestoreService.updateWordProgress(uid!, targetWord, 1, translation: correctAns);
    }

    _textController.clear();
    if (!mounted) return;

    if (_currentIndex < widget.questions.length - 1) {
      setState(() {
        _currentIndex++;
        _spokenText = '';
        _speakingMode = SpeakingMode.microphone;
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
    _amplitudeSub?.cancel();
    _silenceTimer?.cancel();
    try { _speechRecognition?.abort(); } catch (_) {}
    flutterTts.stop();
    _audioRecorder?.dispose();
    _textController.dispose();
    _confettiController.dispose();
    super.dispose();
  }

  // ════════════════════════════════════════════════════════
  // BUILD
  // ════════════════════════════════════════════════════════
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
        title: Text(widget.topic,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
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
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Câu ${_currentIndex + 1} / ${widget.questions.length}',
                      style: const TextStyle(
                          color: Color(0xFF00B0FF),
                          fontWeight: FontWeight.bold,
                          fontSize: 16),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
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
                            iconSize: 64,
                            color: const Color(0xFF00E676),
                            icon: const Icon(Icons.volume_up_rounded),
                            onPressed: () => _speak(currentQ['audio_text']),
                          ),
                          const SizedBox(height: 16),
                        ],
                        Text(
                          currentQ['question'] ?? '',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontSize: 20, color: Colors.white, height: 1.5),
                        ),
                        if (type == 'speaking') ...[
                          const SizedBox(height: 24),
                          Text(
                            currentQ['target_word'] ?? '',
                            style: const TextStyle(
                                fontSize: 36,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFFD500F9)),
                          ),
                          const SizedBox(height: 12),
                          IconButton(
                            icon: const Icon(Icons.volume_up,
                                color: Colors.white54, size: 32),
                            onPressed: () =>
                                _speak(currentQ['target_word'] ?? ''),
                          ),
                        ],
                      ]),
                    ),
                    const SizedBox(height: 40),
                    if (type == 'multiple_choice')
                      Wrap(
                        spacing: 16,
                        runSpacing: 16,
                        alignment: WrapAlignment.center,
                        children: (currentQ['options'] as List<dynamic>)
                            .map((opt) => SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF1E1E1E),
                              padding: const EdgeInsets.symmetric(
                                  vertical: 20),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                                side: const BorderSide(
                                    color: Colors.white24),
                              ),
                            ),
                            onPressed: () =>
                                _handleAnswer(opt.toString()),
                            child: Text(opt.toString(),
                                style: const TextStyle(
                                    color: Colors.white, fontSize: 16)),
                          ),
                        ))
                            .toList(),
                      )
                    else if (type == 'speaking')
                      _buildSpeakingInput(currentQ)
                    else
                      TextField(
                        controller: _textController,
                        onSubmitted: _handleAnswer,
                        style:
                        const TextStyle(color: Colors.white, fontSize: 18),
                        textAlign: TextAlign.center,
                        decoration: InputDecoration(
                          hintText: 'Nhập đáp án...',
                          hintStyle:
                          const TextStyle(color: Colors.white38),
                          fillColor: const Color(0xFF1E1E1E),
                          filled: true,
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
      ),
    );
  }

  Widget _buildSpeakingInput(Map<String, dynamic> currentQ) {
    return Column(children: [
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
                if (kIsWeb) {
                  try { _speechRecognition?.stop(); } catch (_) {}
                } else {
                  _audioRecorder?.stop().catchError((_) {});
                }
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
          width: 80,
          height: 80,
          decoration: BoxDecoration(
            color: _isProcessingAI
                ? Colors.grey.shade800
                : (_isRecording
                ? const Color(0xFFFF007F)
                : const Color(0xFF1E1E1E)),
            shape: BoxShape.circle,
            border: Border.all(
              color: _isProcessingAI
                  ? Colors.grey
                  : (_isRecording
                  ? const Color(0xFFFF007F)
                  : const Color(0xFFD500F9)),
              width: 3,
            ),
            boxShadow: _isRecording
                ? [
              BoxShadow(
                  color: const Color(0xFFFF007F).withOpacity(0.5),
                  blurRadius: 20,
                  spreadRadius: 5)
            ]
                : [],
          ),
          child: _isProcessingAI
              ? const Padding(
            padding: EdgeInsets.all(20),
            child: CircularProgressIndicator(
                color: Colors.white, strokeWidth: 2.5),
          )
              : Icon(
            _isRecording ? Icons.stop : Icons.mic,
            color: Colors.white,
            size: 40,
          ),
        ),
      ),
      const SizedBox(height: 12),
      Text(
        _isProcessingAI
            ? 'Đang xử lý...'
            : (_isRecording
            ? (kIsWeb
            ? '🎤 Đang nghe... Bấm ■ để dừng'
            : 'Đang thu âm... Bấm để dừng')
            : 'Chạm để bắt đầu nói'),
        style: TextStyle(
          color: _isProcessingAI
              ? Colors.grey
              : (_isRecording
              ? const Color(0xFFFF007F)
              : Colors.white54),
          fontSize: 14,
        ),
      ),
      if (_spokenText.isNotEmpty) ...[
        const SizedBox(height: 16),
        Text(
          _isProcessingAI
              ? _spokenText
              : 'Nhận dạng được: "$_spokenText"',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: _isProcessingAI ? Colors.white38 : Colors.white,
            fontSize: 16,
            fontStyle: FontStyle.italic,
          ),
        ),
      ],
      if (!_isRecording && !_isProcessingAI) ...[
        const SizedBox(height: 16),
        TextButton.icon(
          onPressed: () => setState(() {
            _speakingMode = SpeakingMode.typing;
            _spokenText = '';
          }),
          icon: const Icon(Icons.keyboard_alt_outlined,
              color: Colors.white38, size: 16),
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
          fillColor: const Color(0xFF1E1E1E),
          filled: true,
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
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16)),
          ),
          onPressed: () {
            final val = _textController.text.trim();
            if (val.isNotEmpty) _handleAnswer(val);
          },
          child: const Text(
            'XÁC NHẬN',
            style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 16),
          ),
        ),
      ),
    ]);
  }

  Widget _buildResultScreen() {
    bool isPerfect = _score == widget.questions.length;
    Color mainColor =
    isPerfect ? const Color(0xFF00E676) : const Color(0xFFFF9100);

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
                  Icon(
                      isPerfect ? Icons.emoji_events : Icons.stars,
                      color: mainColor,
                      size: 120),
                  const SizedBox(height: 24),
                  Text(
                    isPerfect ? 'XUẤT SẮC!' : 'CỐ LÊN NHÉ!',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 32,
                        fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  Text('Điểm của bạn: $_score / ${widget.questions.length}',
                      style:
                      const TextStyle(color: Colors.white, fontSize: 20)),
                  const SizedBox(height: 16),
                  Text(
                    isPerfect
                        ? 'Bạn đã thuộc toàn bộ từ vựng và mở khóa chặng tiếp theo!'
                        : 'Bạn cần đạt 100% số điểm để mở khóa bài học tiếp theo. Hãy ôn lại nhé!',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        color: Colors.white70, fontSize: 16),
                  ),
                  const SizedBox(height: 40),
                  NeonButton(
                      text: 'QUAY LẠI LỘ TRÌNH',
                      onPressed: () => Navigator.pop(context)),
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
                maxBlastForce: 5,
                minBlastForce: 2,
                emissionFrequency: 0.05,
                numberOfParticles: 20,
                gravity: 0.1,
                colors: const [
                  Colors.green,
                  Colors.blue,
                  Colors.pink,
                  Colors.orange,
                  Colors.purple
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _ModeChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ModeChip(
      {required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? const Color(0xFFD500F9).withOpacity(0.15)
              : const Color(0xFF1E1E1E),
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
            fontWeight:
            selected ? FontWeight.bold : FontWeight.normal,
            fontSize: 14,
          ),
        ),
      ),
    );
  }
}