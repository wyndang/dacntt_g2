import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class LocalDbService {
  // Định nghĩa các Key để lưu trong ổ cứng điện thoại
  static const String _fallbackQuizKey = 'offline_fallback_quiz';
  static const String _offlineVocabKey = 'offline_vocabulary';

  // ==========================================
  // 1. CHỨC NĂNG LƯU BỘ ĐỀ QUIZ DỰ PHÒNG
  // ==========================================

  // Hàm này sẽ được gọi khi ứng dụng có mạng, tải đề về và lưu dự trữ
  Future<void> saveFallbackQuiz(List<Map<String, dynamic>> quizData) async {
    final prefs = await SharedPreferences.getInstance();
    // Biến mảng JSON thành chuỗi String để lưu vào ổ cứng
    String jsonString = jsonEncode(quizData);
    await prefs.setString(_fallbackQuizKey, jsonString);
  }

  // Hàm này được gọi khi MẤT MẠNG để lôi đề dự phòng ra xài
  Future<List<Map<String, dynamic>>> getFallbackQuiz() async {
    final prefs = await SharedPreferences.getInstance();
    String? jsonString = prefs.getString(_fallbackQuizKey);

    if (jsonString != null) {
      // Trả về bộ đề đã lưu trên máy
      List<dynamic> decoded = jsonDecode(jsonString);
      return List<Map<String, dynamic>>.from(decoded);
    }

    // Nếu trong máy hoàn toàn trống rỗng (chưa từng lưu), trả về bộ đề cứng mặc định
    return [
      {
        "type": "multiple_choice",
        "question": "The neon lights of the cyberpunk city are extremely ___ at night, making it hard to sleep.",
        "options": ["bright", "brightly", "brightness", "brighten"],
        "answer": "bright"
      },
      {
        "type": "fill_blank",
        "question": "He was very ___ in his effort to learn English. He studied every single day without giving up. (Hint: starts with 'p')",
        "answer": "persistent"
      }
    ];
  }

  // ==========================================
  // 2. CHỨC NĂNG LƯU TỪ VỰNG OFFLINE (DAILY REVIEW)
  // ==========================================

  Future<void> saveOfflineVocab(List<Map<String, dynamic>> words) async {
    final prefs = await SharedPreferences.getInstance();
    String jsonString = jsonEncode(words);
    await prefs.setString(_offlineVocabKey, jsonString);
  }

  Future<List<Map<String, dynamic>>> getOfflineVocab() async {
    final prefs = await SharedPreferences.getInstance();
    String? jsonString = prefs.getString(_offlineVocabKey);

    if (jsonString != null) {
      List<dynamic> decoded = jsonDecode(jsonString);
      return List<Map<String, dynamic>>.from(decoded);
    }
    return [];
  }
}