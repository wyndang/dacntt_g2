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
      'total_score': 0, // Điểm kinh nghiệm chung
      'streak': 0,
      'words_mastered': 0,
      'accuracy_rate': 0.0,
      'total_quizzes': 0,
      'created_at': FieldValue.serverTimestamp(),

      // --- CÁC TRƯỜNG MỚI CHO TÍNH NĂNG PREMIUM ---
      'xu_coin': 50, // Tặng tân thủ 50 xu nạp
      'is_vip': false, // Trạng thái tài khoản VIP
      'ai_usage_count': 0, // Lượt đã dùng AI trong ngày
      'last_ai_usage_date': '', // Ngày dùng AI gần nhất để reset
      'extra_ai_quota': 0, // Số lượt AI mua thêm bằng xu
      'unlocked_frames': ['default'], // Khung avatar đã mua
      'equipped_frame': 'default', // Khung đang sử dụng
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

  // --- 3. BẢNG XẾP HẠNG CŨ (Đổi tên để không xung đột với Giai đoạn 3) ---
  Future<QuerySnapshot> getPaginatedLeaderboard({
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
        .snapshots(includeMetadataChanges: true);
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
      String word = questionData['target_word']?.toString().trim() ?? '';

      // SỬA TẠI ĐÂY: Quét tất cả các key có thể chứa nghĩa Tiếng Việt để lưu vào trường 'translation'
      String translation = questionData['translation'] ??
          questionData['vietnamese'] ??
          questionData['meaning'] ??
          questionData['answer'] ?? // Thường AI Quiz trả về đáp án là nghĩa ở đây
          '';

      if (word.isEmpty) {
        word = questionData['answer']?.toString().trim() ?? '';
        translation = questionData['question']?.toString() ?? '';
      }

      final wordId = word.replaceAll(' ', '_').toLowerCase();
      if (wordId.isEmpty) return;

      final docRef = _db.collection('users').doc(uid).collection('words').doc(wordId);

      await docRef.set({
        'word': word,
        'translation': translation, // Lưu nghĩa chuẩn vào đây
        'pronunciation': questionData['pronunciation'] ?? questionData['phonetic'] ?? '',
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

  Future<void> equipItem(String uid, String itemType, String itemId) async {
    String fieldName = itemType == 'border' ? 'equipped_frame' : 'equipped_$itemType';
    await _db.collection('users').doc(uid).update({
      fieldName: itemId,
    });
  }

  // Kích hoạt Huy hiệu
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
      'night_owl': DateTime.now().hour >= 0 && DateTime.now().hour <= 3,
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
        'total_score': FieldValue.increment(newlyUnlocked.length * 100),
      });
    }
  }

  // ==========================================
  // --- QUẢN LÝ CUSTOM TOPICS & AI DECKS ---
  // ==========================================

  Future<List<String>> getCustomTopics(String uid) async {
    try {
      final doc = await _db.collection('users').doc(uid).get(const GetOptions(source: Source.serverAndCache));
      if (doc.exists) return List<String>.from(doc.data()?['custom_topics'] ?? []);
    } catch (e) {
      try {
        final docCache = await _db.collection('users').doc(uid).get(const GetOptions(source: Source.cache));
        if (docCache.exists) return List<String>.from(docCache.data()?['custom_topics'] ?? []);
      } catch (_) {}
    }
    return [];
  }

  Future<void> addCustomTopic(String uid, String topic) async {
    await _db.collection('users').doc(uid).set({
      'custom_topics': FieldValue.arrayUnion([topic])
    }, SetOptions(merge: true));
  }

  Future<void> saveFlashcardDeck(String uid, String title, String topic, List<dynamic> words) async {
    await _db.collection('users').doc(uid).collection('flashcard_decks').add({
      'title': title,
      'topic': topic,
      'words': words,
      'created_at': FieldValue.serverTimestamp(),
    });
  }

  Stream<QuerySnapshot> getUserDecksStream(String uid) {
    return _db.collection('users').doc(uid).collection('flashcard_decks')
        .orderBy('created_at', descending: true).snapshots();
  }

  Future<void> deleteFlashcardDeck(String uid, String deckId) async {
    await _db.collection('users').doc(uid).collection('flashcard_decks').doc(deckId).delete();
  }

  // ==========================================
  // --- TÍNH NĂNG SMART NAMING & SMART REVIEW CHECK ---
  // ==========================================

  Future<int> countDecksWithSameBaseName(String uid, String baseName) async {
    final snapshot = await _db.collection('users').doc(uid).collection('flashcard_decks')
        .where('original_name', isEqualTo: baseName)
        .get();
    return snapshot.docs.length;
  }

  Future<void> saveFlashcardDeckSmart(String uid, String finalTitle, String originalName, String broadCategory, List<dynamic> words) async {
    await _db.collection('users').doc(uid).collection('flashcard_decks').add({
      'title': finalTitle,
      'original_name': originalName,
      'topic': broadCategory,
      'words': words,
      'created_at': FieldValue.serverTimestamp(),
    });
  }

  Future<bool> hasPendingHardWords(String uid) async {
    final snapshot = await _db.collection('users').doc(uid).collection('words')
        .where('easiness', isLessThan: 2.5)
        .limit(1)
        .get();
    return snapshot.docs.isNotEmpty;
  }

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
      final sm2Snapshot = await _db.collection('users').doc(uid).collection('words')
          .where('easiness', isLessThan: 2.5).get();
      for (var doc in sm2Snapshot.docs) {
        uniqueIds.add(doc.id);
      }

      final mistakeSnapshot = await _db.collection('users').doc(uid).collection('words')
          .where('repetitions', isEqualTo: 0).get();
      for (var doc in mistakeSnapshot.docs) {
        uniqueIds.add(doc.id);
      }
    } catch (e) {
      print("Error counting pending words: $e");
    }

    return uniqueIds.length;
  }

  // ==========================================
  // BỔ SUNG CÁC HÀM CỦA GIAI ĐOẠN 1 VÀ 2
  // ==========================================

  // Hàm mở khóa bài học trong Lộ trình
  Future<void> unlockNextModule(String uid, String level, int completedModuleId) async {
    try {
      final docRef = _db.collection('users').doc(uid);
      final docSnap = await docRef.get();
      if (docSnap.exists) {
        Map<String, dynamic> data = docSnap.data() as Map<String, dynamic>;
        Map<String, dynamic> progress = data['module_progress'] != null
            ? Map<String, dynamic>.from(data['module_progress'])
            : {};

        int currentMaxModule = progress[level] ?? 1;

        if (completedModuleId >= currentMaxModule) {
          progress[level] = completedModuleId + 1;
          await docRef.update({'module_progress': progress});
        }
      }
    } catch (e) {
      print("Lỗi khi mở khóa module: $e");
    }
  }

  // Hàm cập nhật tiến độ ôn tập theo chuẩn SM-2
  Future<void> updateSM2Record(String uid, Map<String, dynamic> wordData, int quality) async {
    try {
      final String word = wordData['target_word'] ?? wordData['word'];
      final docRef = _db.collection('users').doc(uid).collection('spaced_repetition').doc(word);

      final docSnap = await docRef.get();

      int repetitions = 0;
      double easinessFactor = 2.5;
      int interval = 1;

      if (docSnap.exists) {
        final data = docSnap.data() as Map<String, dynamic>;
        repetitions = data['repetitions'] ?? 0;
        easinessFactor = (data['easiness_factor'] ?? 2.5).toDouble();
        interval = data['interval'] ?? 1;
      }

      easinessFactor = easinessFactor + (0.1 - (5 - quality) * (0.08 + (5 - quality) * 0.02));
      if (easinessFactor < 1.3) easinessFactor = 1.3;

      if (quality < 3) {
        repetitions = 0;
        interval = 1;
      } else {
        if (repetitions == 0) {
          interval = 1;
        } else if (repetitions == 1) {
          interval = 6;
        } else {
          interval = (interval * easinessFactor).round();
        }
        repetitions++;
      }

      DateTime nextReviewDate = DateTime.now().add(Duration(days: interval));
      String nextReviewIso = nextReviewDate.toIso8601String().split('T')[0];

      await docRef.set({
        'word': word,
        'meaning': wordData['answer'] ?? wordData['meaning'] ?? '',
        'repetitions': repetitions,
        'easiness_factor': easinessFactor,
        'interval': interval,
        'next_review_date': nextReviewIso,
        'last_reviewed': DateTime.now().toIso8601String(),
      }, SetOptions(merge: true));

    } catch (e) {
      print("Lỗi khi cập nhật SM-2: $e");
    }
  }

  // HÀM LẤY DỮ LIỆU ÔN TẬP CHO DAILY REVIEW
  Future<List<Map<String, dynamic>>> getDueReviewsRaw(String uid) async {
    try {
      String todayStr = DateTime.now().toIso8601String().split('T')[0];
      final querySnapshot = await _db
          .collection('users')
          .doc(uid)
          .collection('spaced_repetition')
          .where('next_review_date', isLessThanOrEqualTo: todayStr)
          .get();

      return querySnapshot.docs.map((doc) => doc.data()).toList();
    } catch (e) {
      print("Error getting raw due reviews: $e");
      return [];
    }
  }

  // HÀM KIỂM TRA LƯỢT DÙNG AI (Chống Spam)
  // HÀM KIỂM TRA LƯỢT DÙNG AI (Chống Spam) - FIX LỖI VIP & RESET NGÀY MỚI
  Future<bool> checkAndConsumeAiQuota(String uid) async {
    try {
      final docRef = _db.collection('users').doc(uid);
      final docSnap = await docRef.get();

      if (docSnap.exists) {
        final data = docSnap.data() as Map<String, dynamic>;
        String todayStr = DateTime.now().toIso8601String().split('T')[0]; // Ngày hiện tại

        Map<String, dynamic> quota = data['ai_quota'] != null
            ? Map<String, dynamic>.from(data['ai_quota'])
            : {};

        String lastDate = quota['last_date'] ?? '';
        int remaining = quota['remaining'] ?? 3;
        bool isVip = data['is_vip'] ?? false;
        int extraQuota = data['extra_ai_quota'] ?? 0; // Lượt mua thêm bằng xu

        // Cấu hình giới hạn: VIP = 10 lần/ngày, Thường = 3 lần/ngày
        int dailyLimit = isVip ? 10 : 3;

        // KIỂM TRA 1: NẾU ĐÃ SANG NGÀY MỚI -> RESET LƯỢT
        if (lastDate != todayStr) {
          await docRef.update({
            'ai_quota': {
              'last_date': todayStr,
              'remaining': dailyLimit - 1 // Đã dùng 1 lượt của ngày mới
            }
          });
          return true;
        }

        // KIỂM TRA 2: VẪN TRONG NGÀY CŨ
        else {
          if (remaining > 0) {
            // Còn lượt miễn phí -> Trừ 1
            await docRef.update({
              'ai_quota': {'last_date': todayStr, 'remaining': remaining - 1}
            });
            return true;
          } else if (extraQuota > 0) {
            // Hết miễn phí nhưng CÒN lượt nạp thêm -> Trừ 1 lượt extra
            await docRef.update({
              'extra_ai_quota': extraQuota - 1
            });
            return true;
          } else {
            // Hoàn toàn cạn kiệt
            return false;
          }
        }
      }
      return false;
    } catch (e) {
      print("Lỗi check AI Quota: $e");
      return false;
    }
  }
  // ==========================================
  // --- BỔ SUNG GIAI ĐOẠN 3: HỆ THỐNG GAMIFICATION (XP & DANH HIỆU) ---
  // ==========================================

  // 1. Hàm cộng XP và cập nhật Danh hiệu (Title)
  Future<void> addXPAndCheckLevel(String uid, int xpToAdd) async {
    try {
      final docRef = _db.collection('users').doc(uid);
      final docSnap = await docRef.get();

      if (docSnap.exists) {
        final data = docSnap.data() as Map<String, dynamic>;
        int currentXP = data['xp'] ?? 0;
        int newXP = currentXP + xpToAdd;

        // Logic thăng cấp
        String newTitle = "Novice";
        if (newXP >= 500 && newXP < 2000) {
          newTitle = "Scholar";
        } else if (newXP >= 2000) {
          newTitle = "Master";
        }

        await docRef.update({
          'xp': newXP,
          'title': newTitle,
        });
      }
    } catch (e) {
      print("Lỗi khi cộng XP: $e");
    }
  }

  // 2. Bảng xếp hạng Giai đoạn 3 (Lấy top 50 người dùng có XP cao nhất)
  Future<List<Map<String, dynamic>>> getLeaderboard() async {
    try {
      final querySnapshot = await _db.collection('users')
          .orderBy('xp', descending: true)
          .limit(50)
          .get();

      return querySnapshot.docs.map((doc) => doc.data() as Map<String, dynamic>).toList();
    } catch (e) {
      print("Lỗi tải Bảng xếp hạng XP: $e");
      return [];
    }
  }
  // =======================================================
  // THÊM 2 HÀM NÀY VÀO ĐỂ FIX LỖI Ở ADAPTIVE_PRACTICE_SCREEN
  // =======================================================

  /// Hàm cộng điểm XP cho người dùng
  Future<void> addXp(String uid, int xpToAdd) async {
    try {
      final userRef = _db.collection('users').doc(uid);
      await _db.runTransaction((transaction) async {
        final snapshot = await transaction.get(userRef);
        if (!snapshot.exists) return;

        int currentXp = snapshot.data()?['xp'] ?? 0;
        transaction.update(userRef, {'xp': currentXp + xpToAdd});
      });
    } catch (e) {
      print("Lỗi khi cộng XP: $e");
    }
  }

  /// Hàm cập nhật tiến độ học từ vựng (Thuật toán SM-2) - ĐÃ FIX LỖI THIẾU NGHĨA
  Future<void> updateWordProgress(String uid, String word, int grade, {String? translation}) async {
    try {
      final wordsRef = _db.collection('users').doc(uid).collection('words');
      final wordId = word.replaceAll(' ', '_').toLowerCase();
      final docRef = wordsRef.doc(wordId);
      final doc = await docRef.get();

      if (doc.exists) {
        // --- TRƯỜNG HỢP 1: TỪ ĐÃ TỒN TẠI -> CẬP NHẬT CHỈ SỐ SM-2 ---
        final data = doc.data() as Map<String, dynamic>;
        int repetitions = data['repetitions'] ?? 0;
        double easiness = (data['easiness'] ?? 2.5).toDouble();
        int interval = data['interval'] ?? 1;

        // Tính toán thuật toán Spaced Repetition
        if (grade >= 3) {
          if (repetitions == 0) interval = 1;
          else if (repetitions == 1) interval = 6;
          else interval = (interval * easiness).round();
          repetitions++;
        } else {
          repetitions = 0;
          interval = 1;
        }

        easiness = easiness + (0.1 - (5 - grade) * (0.08 + (5 - grade) * 0.02));
        if (easiness < 1.3) easiness = 1.3;

        DateTime nextReview = DateTime.now().add(Duration(days: interval));

        await docRef.update({
          'repetitions': repetitions,
          'easiness': easiness,
          'interval': interval,
          'next_review': nextReview.toIso8601String(),
          // Cập nhật nghĩa nếu trước đó bị thiếu
          if (translation != null && (data['translation'] == null || data['translation'] == 'N/A'))
            'translation': translation,
        });
      } else {
        // --- TRƯỜNG HỢP 2: TỪ MỚI HOÀN TOÀN -> TẠO BẢN GHI CÓ ĐẦY ĐỦ NGHĨA ---
        await docRef.set({
          'word': word,
          'translation': translation ?? 'N/A', // Lưu nghĩa truyền vào hoặc N/A nếu rỗng
          'repetitions': grade >= 3 ? 1 : 0,
          'easiness': 2.5,
          'interval': 1,
          'next_review': DateTime.now().add(const Duration(days: 1)).toIso8601String(),
          'created_at': FieldValue.serverTimestamp(),
        });
      }
    } catch (e) {
      print("Lỗi khi cập nhật tiến độ từ vựng: $e");
    }
  }
  /// Lấy danh sách từ vựng kết hợp: Từ hay quên (SM-2) + Từ đang học (Learning Map)
  Future<List<String>> getWordsForAdaptiveReading(String uid, String currentLevel, int currentModuleId) async {
    List<String> targetWords = [];
    try {
      // 1. Lấy 4 từ vựng hay quên nhất (easiness < 2.5 hoặc repetitions = 0)
      final weakWordsQuery = await _db.collection('users').doc(uid).collection('words')
          .where('easiness', isLessThan: 2.5)
          .orderBy('easiness')
          .limit(4).get();

      for (var doc in weakWordsQuery.docs) {
        targetWords.add(doc.data()['word'] as String);
      }

      // 2. Lấy 4 từ vựng của bài học hiện tại trong Learning Map
      final moduleDoc = await _db.collection('syllabus').doc(currentLevel)
          .collection('modules').doc(currentModuleId.toString()).get();

      if (moduleDoc.exists && moduleDoc.data() != null) {
        List<dynamic> rawWords = moduleDoc.data()!['words'] ?? [];
        rawWords.shuffle(); // Trộn ngẫu nhiên
        for (var i = 0; i < rawWords.length && i < 4; i++) {
          String enWord = (rawWords[i] as Map<String, dynamic>)['en'].toString();
          if (!targetWords.contains(enWord)) targetWords.add(enWord);
        }
      }
    } catch (e) {
      print("Lỗi lấy dữ liệu Reading: $e");
    }
    return targetWords;
  }
  // ===================================================================
  // CÁC HÀM XỬ LÝ TÍNH NĂNG PREMIUM, NẠP TIỀN & VIP
  // ===================================================================


  // 2. Mua thêm lượt AI bằng Xu
  Future<bool> buyExtraAiQuota(String uid, int costXu) async {
    final doc = await _db.collection('users').doc(uid).get();
    int currentXu = doc.data()?['xu_coin'] ?? 0;

    if (currentXu >= costXu) {
      await _db.collection('users').doc(uid).update({
        'xu_coin': currentXu - costXu, // Trừ tiền
        'extra_ai_quota': FieldValue.increment(1) // Cộng 1 lượt
      });
      return true;
    }
    return false; // Không đủ tiền
  }

  // 3. Mua quyền bỏ qua bài học (Skip Lesson) trên Learning Map
  // 3. Mua quyền bỏ qua bài học (Skip Lesson) trên Learning Map
  Future<bool> unlockModuleWithXu(String uid, String level, int targetModuleId, int costXu) async {
    final docRef = _db.collection('users').doc(uid);
    final doc = await docRef.get();

    if (!doc.exists) return false;

    int currentXu = doc.data()?['xu_coin'] ?? 0;

    if (currentXu >= costXu) {
      // 1. Khấu trừ xu
      // 2. Cập nhật module_progress giống như hàm unlockNextModule
      Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
      Map<String, dynamic> progress = data['module_progress'] != null
          ? Map<String, dynamic>.from(data['module_progress'])
          : {};

      // Cập nhật module mới đã mở khóa
      progress[level] = targetModuleId;

      await docRef.update({
        'xu_coin': currentXu - costXu,
        'module_progress': progress,
      });

      return true;
    }
    return false;
  }

  // 4. Mua khung Avatar cao cấp
  Future<bool> buyPremiumFrame(String uid, String frameId, int costXu) async {
    final doc = await _db.collection('users').doc(uid).get();
    int currentXu = doc.data()?['xu_coin'] ?? 0;
    List<dynamic> unlockedFrames = doc.data()?['unlocked_frames'] ?? ['default'];

    if (currentXu >= costXu && !unlockedFrames.contains(frameId)) {
      unlockedFrames.add(frameId);
      await _db.collection('users').doc(uid).update({
        'xu_coin': currentXu - costXu,
        'unlocked_frames': unlockedFrames,
        'equipped_frame': frameId // Trang bị luôn sau khi mua
      });
      return true;
    }
    return false;
  }

  // 5. Nâng cấp VIP (Demo: Mua VIP 1 tháng bằng 500 Xu)
  Future<bool> upgradeToVIP(String uid, int costXu) async {
    final doc = await _db.collection('users').doc(uid).get();
    int currentXu = doc.data()?['xu_coin'] ?? 0;

    if (currentXu >= costXu) {
      await _db.collection('users').doc(uid).update({
        'xu_coin': currentXu - costXu,
        'is_vip': true,
      });
      return true;
    }
    return false;
  }
  // HÀM ĐỒNG BỘ DỮ LIỆU CHO TÀI KHOẢN CŨ (Cần thiết để không bị sập app)
  Future<void> migrateOldAccountData(String uid) async {
    try {
      final doc = await _db.collection('users').doc(uid).get();
      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>;
        Map<String, dynamic> updates = {};

        if (!data.containsKey('xu_coin')) updates['xu_coin'] = 0;
        if (!data.containsKey('is_vip')) updates['is_vip'] = false;
        if (!data.containsKey('unlocked_frames')) updates['unlocked_frames'] = ['default'];
        if (!data.containsKey('equipped_frame')) updates['equipped_frame'] = 'default';

        if (updates.isNotEmpty) {
          await _db.collection('users').doc(uid).update(updates);
        }
      }
    } catch (e) { print("Migration error: $e"); }
  }
}