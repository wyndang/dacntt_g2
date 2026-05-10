import 'dart:convert';
import 'dart:math';
import 'package:flutter/services.dart';

class OfflineQuizService {
  // Hàm này trả về đúng cấu trúc List y hệt như Backend Python trả về
  Future<List<Map<String, dynamic>>> generateOfflineQuiz(String cefrLevel, List<String> interests) async {
    try {
      // 1. Tải nội dung file JSON từ thư mục assets
      String jsonString = await rootBundle.loadString('assets/offline_quiz_bank.json');
      Map<String, dynamic> quizBank = jsonDecode(jsonString);

      List<Map<String, dynamic>> finalQuestions = [];

      // 2. Tìm đúng mảng dữ liệu theo CEFR Level (Ví dụ: "A2")
      // Nếu user thuộc trình độ lạ không có trong file, cho mặc định là A2
      String targetLevel = quizBank.containsKey(cefrLevel) ? cefrLevel : "A2";
      Map<String, dynamic> levelData = quizBank[targetLevel];

      // 3. Quét qua các sở thích (interests) của User
      for (String topic in interests) {
        if (levelData.containsKey(topic)) {
          List<dynamic> topicQuestions = levelData[topic];
          // Ép kiểu về List<Map<String, dynamic>> và thêm vào rổ chung
          finalQuestions.addAll(topicQuestions.map((q) => Map<String, dynamic>.from(q)));
        }
      }

      // 4. Fallback (Dự phòng): Nếu sở thích của user không trùng với Topic nào trong file
      // -> Lôi TẤT CẢ câu hỏi của Level đó ra trộn chung
      if (finalQuestions.isEmpty) {
        levelData.forEach((key, value) {
          List<dynamic> topicQs = value;
          finalQuestions.addAll(topicQs.map((q) => Map<String, dynamic>.from(q)));
        });
      }

      // 5. Xáo trộn vị trí ngẫu nhiên (Shuffle)
      finalQuestions.shuffle(Random());

      // 6. Cắt lấy đúng 10 câu hỏi (Nếu kho không đủ 10 câu thì lấy hết)
      return finalQuestions.take(10).toList();
    } catch (e) {
      print("Lỗi khi load Quiz Offline: $e");
      return []; // Nếu có lỗi nghiêm trọng trả về mảng rỗng
    }
  }
}