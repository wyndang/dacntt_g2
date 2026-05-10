import 'package:flutter/material.dart';
import '../../widgets/neon_button.dart';
import '../adaptive_learning/flashcard_screen.dart'; // Mở comment ở phần sau

class PlacementTestScreen extends StatefulWidget {
  const PlacementTestScreen({super.key});

  @override
  State<PlacementTestScreen> createState() => _PlacementTestScreenState();
}

class _PlacementTestScreenState extends State<PlacementTestScreen> {
  // Trạng thái Bước hiện tại: 0 (Chọn sở thích), 1 (Làm bài test)
  int _currentStep = 0;

  // --- DATA CHO BƯỚC 1: SỞ THÍCH ---
  final List<String> _availableHobbies = [
    'Technology', 'Music', 'Sports', 'Movies', 'Gaming',
    'Travel', 'Reading', 'Cooking', 'Art', 'Business'
  ];
  final List<String> _selectedHobbies = [];

  // --- MOCK DATA CHO BƯỚC 2: CÂU HỎI TEST ---
  final PageController _pageController = PageController();
  int _currentQuestionIndex = 0;
  final Map<int, String> _userAnswers = {};

  final List<Map<String, dynamic>> _mockQuestions = [
    {
      'id': 'q1',
      'content': 'I ___ to the store yesterday to buy some milk.',
      'options': ['go', 'went', 'gone', 'going'],
      'category': 'Grammar'
    },
    {
      'id': 'q2',
      'content': 'She is very ___ about the upcoming presentation.',
      'options': ['anxiety', 'anxious', 'anxiously', 'anxieties'],
      'category': 'Vocabulary'
    },
    {
      'id': 'q3',
      'content': 'It’s raining cats and ___. We should stay inside.',
      'options': ['dogs', 'mice', 'birds', 'pigs'],
      'category': 'Idioms'
    },
  ];

  void _submitTest() {
    // Theo tài liệu: Gửi kết quả bài test đầu vào (dạng JSON) cho AΙ[cite: 13].
    // AI sẽ phân tích không chỉ số câu đúng, mà còn là loại từ vựng người dùng hay sai (VD: sai nhiều về Idioms, Phrasal Verbs hay Grammar)[cite: 14].
    print('--- DỮ LIỆU GỬI CHO AI (JSON) ---');
    print('Hobbies: $_selectedHobbies');
    print('Answers: $_userAnswers');

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(
        child: CircularProgressIndicator(color: Color(0xFFFF007F)), // Neon Pink
      ),
    );

    // Giả lập delay chờ Gemini AI phản hồi
    Future.delayed(const Duration(seconds: 2), () {
      Navigator.pop(context); // Tắt loading
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('AI Đánh giá: Trình độ của bạn là B1!')),
      );
      // Chuyển sang màn hình Học Thích ứng
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const FlashcardScreen()));
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _currentStep == 0 ? 'PERSONALIZE' : 'PLACEMENT TEST',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            letterSpacing: 2,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4.0),
          child: LinearProgressIndicator(
            value: _currentStep == 0
                ? 0.3
                : 0.3 + (0.7 * ((_currentQuestionIndex + 1) / _mockQuestions.length)),
            backgroundColor: Colors.white10,
            valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFFF007F)),
          ),
        ),
      ),
      body: SafeArea(
        child: Center( // Căn giữa cho Web/Tablet
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600), // Khóa width tối đa
            child: _currentStep == 0 ? _buildHobbiesStep() : _buildTestStep(),
          ),
        ),
      ),
    );
  }

  // --- BƯỚC 1: GIAO DIỆN CHỌN SỞ THÍCH ---
  Widget _buildHobbiesStep() {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'What are you interested in?',
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: Colors.white),
          ),
          const SizedBox(height: 12),
          const Text(
            'Select topics to let AI generate personalized English examples for you.',
            style: TextStyle(fontSize: 16, color: Colors.white54, height: 1.5),
          ),
          const SizedBox(height: 32),
          Expanded(
            child: SingleChildScrollView(
              child: Wrap(
                spacing: 12.0,
                runSpacing: 16.0,
                children: _availableHobbies.map((hobby) {
                  final isSelected = _selectedHobbies.contains(hobby);
                  return FilterChip(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    label: Text(
                        hobby,
                        style: TextStyle(
                          color: isSelected ? Colors.white : Colors.white70,
                          fontSize: 16,
                        )
                    ),
                    selected: isSelected,
                    onSelected: (bool selected) {
                      setState(() {
                        if (selected) {
                          _selectedHobbies.add(hobby);
                        } else {
                          _selectedHobbies.remove(hobby);
                        }
                      });
                    },
                    backgroundColor: const Color(0xFF1A1A1A),
                    selectedColor: const Color(0xFFFF007F).withOpacity(0.2), // Nền hồng nhạt khi chọn
                    checkmarkColor: const Color(0xFFFF007F),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(25),
                      side: BorderSide(
                        color: isSelected ? const Color(0xFFFF007F) : Colors.white12,
                        width: 1.5,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          NeonButton(
            text: 'START TEST',
            onPressed: () {
              if (_selectedHobbies.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Please select at least one hobby!')),
                );
                return;
              }
              setState(() {
                _currentStep = 1;
              });
            },
          ),
        ],
      ),
    );
  }

  // --- BƯỚC 2: GIAO DIỆN BÀI TEST ĐA TẦNG ---
  Widget _buildTestStep() {
    return Column(
      children: [
        Expanded(
          child: PageView.builder(
            controller: _pageController,
            physics: const NeverScrollableScrollPhysics(), // Khóa vuốt tay
            itemCount: _mockQuestions.length,
            itemBuilder: (context, index) {
              final question = _mockQuestions[index];
              final options = question['options'] as List<String>;

              return SingleChildScrollView( // Chống tràn dọc nếu câu hỏi quá dài
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Question ${index + 1} / ${_mockQuestions.length}',
                      style: const TextStyle(
                        color: Color(0xFFD500F9), // Neon Purple
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 20),

                    Container(
                      padding: const EdgeInsets.all(30),
                      decoration: BoxDecoration(
                        color: const Color(0xFF151515),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.white10),
                      ),
                      child: Text(
                        question['content'],
                        style: const TextStyle(fontSize: 24, color: Colors.white, height: 1.5, fontWeight: FontWeight.w500),
                      ),
                    ),
                    const SizedBox(height: 40),

                    ...options.map((option) {
                      final isSelected = _userAnswers[index] == option;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 16.0),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () {
                            setState(() {
                              _userAnswers[index] = option;
                            });
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 24),
                            decoration: BoxDecoration(
                              color: isSelected ? const Color(0xFFFF007F).withOpacity(0.15) : const Color(0xFF1A1A1A),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: isSelected ? const Color(0xFFFF007F) : Colors.transparent,
                                width: 2,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  isSelected ? Icons.check_circle : Icons.circle_outlined,
                                  color: isSelected ? const Color(0xFFFF007F) : Colors.white38,
                                  size: 28,
                                ),
                                const SizedBox(width: 20),
                                Expanded(
                                  child: Text(
                                    option,
                                    style: TextStyle(
                                      fontSize: 18,
                                      color: isSelected ? Colors.white : Colors.white70,
                                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              );
            },
          ),
        ),

        Padding(
          padding: const EdgeInsets.all(24.0),
          child: NeonButton(
            text: _currentQuestionIndex == _mockQuestions.length - 1 ? 'SUBMIT & ANALYZE' : 'NEXT QUESTION',
            onPressed: () {
              if (_userAnswers[_currentQuestionIndex] == null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Please select an answer to continue.')),
                );
                return;
              }

              if (_currentQuestionIndex < _mockQuestions.length - 1) {
                setState(() {
                  _currentQuestionIndex++;
                });
                _pageController.nextPage(
                  duration: const Duration(milliseconds: 500),
                  curve: Curves.fastOutSlowIn,
                );
              } else {
                _submitTest();
              }
            },
          ),
        ),
      ],
    );
  }
}