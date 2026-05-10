import 'package:cloud_firestore/cloud_firestore.dart';

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // --- 1. USERS PROFILE ---
  Future<void> createUserDocument({required String uid, required String email, required String fullName}) async {
    await _db.collection('users').doc(uid).set({
      'uid': uid,
      'email': email,
      'full_name': fullName,
      'avatar_url': 'https://api.dicebear.com/7.x/bottts/png?seed=$uid',
      'hobbies': [],
      'current_cefr_level': 'A1',
      'total_score': 0,
      'streak': 0,
      'words_mastered': 0,
      'accuracy_rate': 0.0,
      'total_quizzes': 0,
      'created_at': FieldValue.serverTimestamp(),
    });
  }

  Future<DocumentSnapshot> getUserProfile(String uid) async {
    return await _db.collection('users').doc(uid).get();
  }

  Future<void> updateUserProfile(String uid, Map<String, dynamic> data) async {
    await _db.collection('users').doc(uid).update(data);
  }

  // --- 2. FLASHCARD DECKS ---
  Future<QuerySnapshot> getDecks({
    required int limit,
    DocumentSnapshot? lastDocument,
    List<dynamic>? userHobbies,
  }) async {
    Query query = _db.collection('flashcard_decks').orderBy('created_at', descending: true);

    if (userHobbies != null && userHobbies.isNotEmpty) {
      query = query.where('topic', whereIn: userHobbies.take(10).toList());
    }

    if (lastDocument != null) {
      query = query.startAfterDocument(lastDocument);
    }

    return await query.limit(limit).get();
  }

  // Lấy số lượng từ cần review hôm nay (next_review_date <= hiện tại)
  Future<int> getDueReviewCount(String uid) async {
    try {
      final snapshot = await _db.collection('learning_progress')
          .where('user_id', isEqualTo: uid)
          .where('next_review_date', isLessThanOrEqualTo: Timestamp.now())
          .get();
      return snapshot.docs.length;
    } catch (e) {
      return 0; // Nếu chưa có data thì trả về 0
    }
  }

  // --- 3. BẢNG XẾP HẠNG (FIX LỖI XOAY LIÊN TỤC) ---
  Future<QuerySnapshot> getLeaderboard({
    required int limit,
    DocumentSnapshot? lastDocument,
  }) async {
    // Chỉ sắp xếp theo total_score để tránh lỗi Composite Index của Firebase
    Query query = _db.collection('users').orderBy('total_score', descending: true);

    if (lastDocument != null) {
      query = query.startAfterDocument(lastDocument);
    }

    return await query.limit(limit).get();
  }

  // --- 4. LƯU KẾT QUẢ AI QUIZ & TÍNH TOÁN THỐNG KÊ (UPDATE) ---
  Future<void> saveQuizResult(
      String uid,
      int earnedPoints,
      int timeTaken,
      int correctAnswers,
      int totalQuestions,
      List<Map<String, dynamic>> quizDetails
      ) async {

    await _db.collection('quiz_history').add({
      'user_id': uid,
      'earned_points': earnedPoints,
      'time_taken': timeTaken,
      'correct_answers': correctAnswers,
      'total_questions': totalQuestions,
      'quiz_details': quizDetails,
      'created_at': FieldValue.serverTimestamp(),
    });

    DocumentSnapshot doc = await _db.collection('users').doc(uid).get();
    if (doc.exists) {
      final data = doc.data() as Map<String, dynamic>;

      // 1. Tính toán Tỷ lệ Chính xác chung
      int totalQuizzes = data['total_quizzes'] ?? 0;
      double currentAccuracy = (data['accuracy_rate'] ?? 0.0).toDouble();
      double sessionAccuracy = (correctAnswers / totalQuestions) * 100;
      double newAccuracy = ((currentAccuracy * totalQuizzes) + sessionAccuracy) / (totalQuizzes + 1);

      // 2. Thêm vào mảng Biểu đồ (Giới hạn lưu 7 phần tử)
      List<dynamic> historyAcc = data['history_accuracy'] ?? [];
      historyAcc.add(sessionAccuracy);
      if (historyAcc.length > 7) {
        historyAcc = historyAcc.sublist(historyAcc.length - 7);
      }

      // 3. Tăng tiến độ Nhiệm vụ Hằng ngày (Quizzes Taken)
      Map<String, dynamic> quests = data['daily_quests'] ?? {};
      String todayStr = DateTime.now().toIso8601String().split('T')[0];

      // Kiểm tra nếu chưa reset ngày, tạo mới Quest cho hôm nay
      if (quests['last_update'] != todayStr) {
        quests = {
          'words_learned': 0,
          'quizzes_taken': 1, // Lần làm quiz đầu tiên trong ngày
          'last_update': todayStr
        };
      } else {
        // Nếu cùng ngày thì cộng dồn lên
        quests['quizzes_taken'] = (quests['quizzes_taken'] ?? 0) + 1;
      }

      // 4. Update tất cả vào User Profile
      await _db.collection('users').doc(uid).update({
        'total_score': FieldValue.increment(earnedPoints),
        'words_mastered': FieldValue.increment(correctAnswers),
        'accuracy_rate': newAccuracy,
        'total_quizzes': FieldValue.increment(1),
        'history_accuracy': historyAcc, // Đẩy biểu đồ mới lên
        'daily_quests': quests, // Đẩy quest mới lên
      });
    }
  }
  // ==========================================
  // --- 5. MY FLASHCARDS (TỪ VỰNG CÁ NHÂN) ---
  // ==========================================

  // Thêm từ vựng vào My Flashcards
  Future<void> addMyFlashcard(String uid, Map<String, dynamic> cardData) async {
    cardData['created_at'] = FieldValue.serverTimestamp(); // Đổi data thành cardData
    await _db.collection('users').doc(uid).collection('my_flashcards').add(cardData);
  }
  // Lấy luồng dữ liệu (Stream) từ vựng theo chủ đề (Tự động cập nhật giao diện khi thêm/xóa)
  Stream<QuerySnapshot> getMyFlashcardsStream(String uid, String topic) {
    return _db.collection('users')
        .doc(uid)
        .collection('my_flashcards')
        .where('topic', isEqualTo: topic)
        .snapshots();
  }

  // Xóa từ vựng
  Future<void> deleteMyFlashcard(String uid, String cardId) async {
    await _db.collection('users').doc(uid).collection('my_flashcards').doc(cardId).delete();
  }
  // ==========================================
  // --- 6. SEED DATA (CHẠY 1 LẦN ĐỂ TẠO DỮ LIỆU MẪU) ---
  // ==========================================
  Future<void> seedSampleDecks() async {
    final decks = _db.collection('flashcard_decks');

    final snapshot = await decks.limit(1).get();
    if (snapshot.docs.isNotEmpty) {
      return; // Nếu đã có dữ liệu thì không tạo lại
    }

    final List<Map<String, dynamic>> sampleDecks = [
      {
        'title': 'Describing Emotions',
        'topic': 'Emotions & States',
        'description': 'Advanced vocabulary to express how you feel.',
        'total_cards': 20,
        'created_at': FieldValue.serverTimestamp(),
      },
      {
        'title': 'Action Verbs for IELTS',
        'topic': 'Action Verbs',
        'description': 'Strong verbs to boost your writing score.',
        'total_cards': 15,
        'created_at': FieldValue.serverTimestamp(),
      },
      {
        'title': 'Common Tech Terms',
        'topic': 'Tech & Science',
        'description': 'Must-know words for the digital age.',
        'total_cards': 30,
        'created_at': FieldValue.serverTimestamp(),
      },
      {
        'title': 'Everyday Idioms',
        'topic': 'Idioms',
        'description': 'Sound like a native speaker with these idioms.',
        'total_cards': 10,
        'created_at': FieldValue.serverTimestamp(),
      }
    ];

    for (var deck in sampleDecks) {
      await decks.add(deck);
    }
  }
  // ==========================================
  // --- 7. XỬ LÝ NHIỆM VỤ HẰNG NGÀY (QUESTS) ---
  // ==========================================
  Future<void> incrementDailyWordsLearned(String uid) async {
    String todayStr = DateTime.now().toIso8601String().split('T')[0];
    DocumentSnapshot doc = await _db.collection('users').doc(uid).get();

    if (doc.exists) {
      final data = doc.data() as Map<String, dynamic>;
      Map<String, dynamic> quests = data['daily_quests'] ?? {};

      if (quests['last_update'] != todayStr) {
        // Nếu qua ngày mới, tạo mới Quest và gán words_learned = 1
        await _db.collection('users').doc(uid).update({
          'daily_quests': {
            'words_learned': 1,
            'quizzes_taken': 0,
            'last_update': todayStr
          }
        });
      } else {
        // Nếu cùng ngày, dùng FieldValue.increment để cộng dồn an toàn
        await _db.collection('users').doc(uid).update({
          'daily_quests.words_learned': FieldValue.increment(1)
        });
      }
    }
  }
  Future<void> saveQuizMistake(String uid, Map<String, dynamic> questionData) async {
    try {
      final answer = questionData['answer'].toString().trim();
      final wordId = answer.replaceAll(' ', '_').toLowerCase();

      final docRef = _db.collection('users').doc(uid).collection('words').doc(wordId);

      // Lưu lại với repetitions = 0 để hệ thống tự hiểu đây là lỗi sai cần ôn tập
      await docRef.set({
        'word': answer,
        'translation': questionData['question'], // Lưu câu hỏi làm ngữ cảnh
        'pronunciation': '',
        'repetitions': 0,
        'easiness': 2.0,
        'interval': 1,
        'next_review': FieldValue.serverTimestamp(),
        'last_reviewed': FieldValue.serverTimestamp()
      }, SetOptions(merge: true));
    } catch (e) {
      print('Error saving quiz mistake: $e');
    }
  }
  // ==========================================
  // --- TÍNH NĂNG DASHBOARD (STREAK, TO REVIEW, REWARD) ---
  // ==========================================


  // 2. Cập nhật Chuỗi ngày học (Streak)
  // Hàm này nên được gọi mỗi khi user hoàn thành 1 hành động học tập (như làm xong quiz/thẻ)
  Future<void> updateLearningStreak(String uid) async {
    final docRef = _db.collection('users').doc(uid);
    final doc = await docRef.get();
    if (!doc.exists) return;

    final data = doc.data() as Map<String, dynamic>;
    final String todayStr = DateTime.now().toIso8601String().split('T')[0];
    final String lastLearningDate = data['last_learning_date'] ?? '';
    int currentStreak = data['streak'] ?? 0;

    // Nếu hôm nay chưa học thì mới tính toán lại
    if (lastLearningDate != todayStr) {
      final yesterdayStr = DateTime.now().subtract(const Duration(days: 1)).toIso8601String().split('T')[0];

      // Nếu hôm qua có học -> Nối chuỗi
      if (lastLearningDate == yesterdayStr) {
        currentStreak += 1;
      } else {
        // Nếu bỏ lỡ hôm qua -> Đứt chuỗi, bắt đầu lại từ 1
        currentStreak = 1;
      }

      await docRef.update({
        'streak': currentStreak,
        'last_learning_date': todayStr,
      });
    }
  }

  // 3. Nhận thưởng Daily Quest
  // 3. Nhận thưởng Daily Quest (Đã tách riêng)
  Future<void> claimDailyReward(String uid, String questType) async {
    final docRef = _db.collection('users').doc(uid);

    await _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(docRef);
      if (!snapshot.exists) return;

      final data = snapshot.data()!;
      int currentScore = data['total_score'] ?? 0;

      // questType có thể là 'words' hoặc 'quizzes'
      transaction.update(docRef, {
        'total_score': currentScore + 25, // Quà: 25 điểm mỗi nhiệm vụ
        'daily_quests.${questType}_reward_claimed': true,
      });
    });
  }
  // ==========================================
  // --- HỆ THỐNG CỬA HÀNG VÀ HUY HIỆU ---
  // ==========================================

  // Mua vật phẩm trong Shop
  Future<bool> purchaseItem(String uid, int cost, String itemType, String itemId) async {
    final docRef = _db.collection('users').doc(uid);
    bool success = false;

    await _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(docRef);
      if (!snapshot.exists) return;

      final data = snapshot.data()!;
      int currentScore = data['total_score'] ?? 0;
      List<dynamic> ownedItems = data['owned_$itemType'] ?? [];

      if (currentScore >= cost && !ownedItems.contains(itemId)) {
        ownedItems.add(itemId);
        transaction.update(docRef, {
          'total_score': currentScore - cost,
          'owned_$itemType': ownedItems,
        });
        success = true;
      }
    });
    return success;
  }

  // Trang bị vật phẩm (Khung Avatar hoặc Danh hiệu)
  Future<void> equipItem(String uid, String itemType, String itemId) async {
    await _db.collection('users').doc(uid).update({
      'equipped_$itemType': itemId,
    });
  }

  // Kích hoạt Huy hiệu (Chèn hàm này vào lúc làm xong Quiz)
  Future<void> checkAndUnlockBadges(String uid, {bool isPerfectQuiz = false}) async {
    final docRef = _db.collection('users').doc(uid);
    final snapshot = await docRef.get();
    if (!snapshot.exists) return;

    final data = snapshot.data()!;
    List<dynamic> unlockedBadges = data['unlocked_badges'] ?? [];
    int streak = data['streak'] ?? 0;
    int wordsMastered = data['words_mastered'] ?? 0;

    Map<String, bool> conditions = {
      'streak_3': streak >= 3,
      'streak_7': streak >= 7,
      'vocab_50': wordsMastered >= 50,
      'perfect_quiz': isPerfectQuiz,
      'night_owl': DateTime.now().hour >= 0 && DateTime.now().hour <= 3, // Học lúc nửa đêm
    };

    List<String> newlyUnlocked = [];
    conditions.forEach((badgeId, isMet) {
      if (isMet && !unlockedBadges.contains(badgeId)) {
        unlockedBadges.add(badgeId);
        newlyUnlocked.add(badgeId);
      }
    });

    if (newlyUnlocked.isNotEmpty) {
      await docRef.update({
        'unlocked_badges': unlockedBadges,
        'total_score': FieldValue.increment(newlyUnlocked.length * 100), // Thưởng 100đ mỗi huy hiệu
      });
    }
  }
  // ==========================================
  // --- QUẢN LÝ CUSTOM TOPICS & AI DECKS ---
  // ==========================================

  // 1. Lấy danh sách Topic do user tự tạo
  Future<List<String>> getCustomTopics(String uid) async {
    final doc = await _db.collection('users').doc(uid).get();
    if (doc.exists) {
      return List<String>.from(doc.data()?['custom_topics'] ?? []);
    }
    return [];
  }

  // 2. Thêm một Topic mới vào danh sách của user
  Future<void> addCustomTopic(String uid, String topic) async {
    await _db.collection('users').doc(uid).set({
      'custom_topics': FieldValue.arrayUnion([topic])
    }, SetOptions(merge: true));
  }

  // 3. Lưu nguyên một bộ Flashcard Deck (AI sinh ra)
  Future<void> saveFlashcardDeck(String uid, String title, String topic, List<dynamic> words) async {
    await _db.collection('users').doc(uid).collection('flashcard_decks').add({
      'title': title,
      'topic': topic,
      'words': words,
      'created_at': FieldValue.serverTimestamp(),
    });
  }

  // 4. Lấy danh sách các bộ Decks của user
  Stream<QuerySnapshot> getUserDecksStream(String uid) {
    return _db.collection('users').doc(uid).collection('flashcard_decks')
        .orderBy('created_at', descending: true).snapshots();
  }

  // 5. Xóa bộ Deck
  Future<void> deleteFlashcardDeck(String uid, String deckId) async {
    await _db.collection('users').doc(uid).collection('flashcard_decks').doc(deckId).delete();
  }
  // ==========================================
  // --- TÍNH NĂNG SMART NAMING & SMART REVIEW CHECK ---
  // ==========================================

  // Đếm xem đã có bao nhiêu bộ bài cùng tên gốc để đánh số thứ tự
  Future<int> countDecksWithSameBaseName(String uid, String baseName) async {
    final snapshot = await _db.collection('users').doc(uid).collection('flashcard_decks')
        .where('original_name', isEqualTo: baseName)
        .get();
    return snapshot.docs.length;
  }

  // Sửa lại hàm lưu Deck để có thêm original_name
  Future<void> saveFlashcardDeckSmart(String uid, String finalTitle, String originalName, String broadCategory, List<dynamic> words) async {
    await _db.collection('users').doc(uid).collection('flashcard_decks').add({
      'title': finalTitle,
      'original_name': originalName,
      'topic': broadCategory,
      'words': words,
      'created_at': FieldValue.serverTimestamp(),
    });
  }

  // Kiểm tra xem có TỪ KHÓ (SM-2) không? (Chỉ cần tìm 1 từ là đủ để mở khóa)
  Future<bool> hasPendingHardWords(String uid) async {
    final snapshot = await _db.collection('users').doc(uid).collection('words')
        .where('easiness', isLessThan: 2.5)
        .limit(1)
        .get();
    return snapshot.docs.isNotEmpty;
  }

  // Kiểm tra xem có TỪ SAI TRONG QUIZ không?
  Future<bool> hasPendingMistakes(String uid) async {
    final snapshot = await _db.collection('users').doc(uid).collection('words')
        .where('repetitions', isEqualTo: 0)
        .limit(1)
        .get();
    return snapshot.docs.isNotEmpty;
  }
  // ==========================================
  // --- ĐẾM TỔNG SỐ TỪ CẦN SMART REVIEW ---
  // ==========================================
  Future<int> getPendingReviewCount(String uid) async {
    Set<String> uniqueIds = {};

    try {
      // 1. Lấy ID các từ SM-2 (easiness < 2.5)
      final sm2Snapshot = await _db.collection('users').doc(uid).collection('words')
          .where('easiness', isLessThan: 2.5).get();
      for (var doc in sm2Snapshot.docs) {
        uniqueIds.add(doc.id);
      }

      // 2. Lấy ID các từ sai Quiz (repetitions == 0)
      final mistakeSnapshot = await _db.collection('users').doc(uid).collection('words')
          .where('repetitions', isEqualTo: 0).get();
      for (var doc in mistakeSnapshot.docs) {
        uniqueIds.add(doc.id);
      }
    } catch (e) {
      print("Error counting pending words: $e");
    }

    // Trả về tổng số lượng từ vựng cần ôn
    return uniqueIds.length;
  }
}