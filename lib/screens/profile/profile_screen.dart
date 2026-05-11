import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../services/firestore_service.dart';
import '../../widgets/neon_button.dart';
import '../../widgets/neon_toast.dart';
import '../../widgets/app_drawer.dart';
import 'reward_shop_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final User? currentUser = FirebaseAuth.instance.currentUser;
  final TextEditingController _nameController = TextEditingController();

  bool _isLoading = true;
  int _totalScore = 0;
  List<String> _selectedHobbies = [];
  String _avatarUrl = '';

  // BIẾN THÔNG TIN TỪ SHOP & BADGES CỦA BẠN
  String _equippedBorder = 'default';
  String _equippedTitle = 'Novice Learner';
  List<dynamic> _unlockedBadges = [];

  // BIẾN GAMIFICATION (GIAI ĐOẠN 3)
  int _xp = 0;
  String _xpTitle = 'Novice';

  final List<String> _availableHobbies = [
    'Technology', 'Music', 'Sports', 'Movies', 'Gaming',
    'Travel', 'Reading', 'Cooking', 'Art', 'Business', 'Science'
  ];

  final Map<String, Color> borderColors = {
    'default': const Color(0xFFFF007F),
    'neon_blue': const Color(0xFF00B0FF),
    'cyber_pink': const Color(0xFFFF007F),
    'gold_legend': const Color(0xFFFFD600),
    'toxic_green': const Color(0xFF00E676),
    'blood_moon': const Color(0xFFFF1744),
    'diamond_tier': const Color(0xFFE040FB),
  };
  final Map<String, Gradient> premiumBorders = {
    'gold_legend': const LinearGradient(colors: [Color(0xFFFFD700), Color(0xFFFF8C00)], begin: Alignment.topLeft, end: Alignment.bottomRight),
    'galaxy_deep': const LinearGradient(colors: [Color(0xFF651FFF), Color(0xFF00E5FF)], begin: Alignment.topRight, end: Alignment.bottomLeft),
    'blood_dragon': const LinearGradient(colors: [Color(0xFFFF1744), Color(0xFFD50000)], begin: Alignment.bottomCenter, end: Alignment.topCenter),
    'rainbow_unicorn': const SweepGradient(colors: [Colors.red, Colors.orange, Colors.yellow, Colors.green, Colors.blue, Colors.purple]),
  };
  final Map<String, Map<String, dynamic>> badgeDefs = {
    'streak_3': {'name': '3-Day Streak', 'icon': Icons.local_fire_department, 'color': Colors.orange},
    'streak_7': {'name': '7-Day Streak', 'icon': Icons.whatshot, 'color': Colors.redAccent},
    'vocab_50': {'name': 'Vocab Hunter', 'icon': Icons.military_tech, 'color': Colors.yellow},
    'perfect_quiz': {'name': 'Flawless', 'icon': Icons.diamond, 'color': Colors.cyan},
    'night_owl': {'name': 'Night Owl', 'icon': Icons.nights_stay, 'color': Colors.deepPurpleAccent},
  };

  @override
  void initState() {
    super.initState();
    _loadUserProfile();
  }

  Future<void> _loadUserProfile() async {
    if (currentUser == null) return;
    try {
      DocumentSnapshot doc = await FirestoreService().getUserProfile(currentUser!.uid);
      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>;
        setState(() {
          _nameController.text = data['full_name'] ?? '';
          _totalScore = data['total_score'] ?? 0;
          _selectedHobbies = List<String>.from(data['hobbies'] ?? data['interests'] ?? []);
          _avatarUrl = data['avatar_url'] ?? '';

          _equippedBorder = data['equipped_frame'] ?? 'default';
          _equippedTitle = data['equipped_title'] ?? 'Novice Learner';
          _unlockedBadges = data['unlocked_badges'] ?? [];

          // LẤY THÊM XP TỪ DATABASE
          _xp = data['xp'] ?? 0;
          _xpTitle = data['title'] ?? 'Novice';

          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() => _isLoading = false);
      if(mounted) showNeonToast(context, 'Error loading profile', isSuccess: false);
    }
  }

  Future<void> _updateProfile() async {
    if (currentUser == null) return;
    if (_nameController.text.trim().isEmpty) {
      showNeonToast(context, 'Name cannot be empty', isSuccess: false);
      return;
    }

    setState(() => _isLoading = true);
    try {
      await FirestoreService().updateUserProfile(currentUser!.uid, {
        'full_name': _nameController.text.trim(),
        'interests': _selectedHobbies,
        'avatar_url': _avatarUrl,
      });
      if(mounted) showNeonToast(context, 'Profile updated successfully!', isSuccess: true);
    } catch (e) {
      if(mounted) showNeonToast(context, 'Update failed', isSuccess: false);
    } finally {
      if(mounted) setState(() => _isLoading = false);
    }
  }

  void _showAvatarPicker() {
    final List<String> robotSeeds = ['Felix', 'Aneka', 'Jack', 'Lucy', 'Leo', 'Molly', 'Sam', 'Zoe', 'Buster', 'Max', 'Oliver', 'Bella'];

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF151515),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: Color(0xFFFF007F))),
        title: const Text('CHOOSE AI AVATAR', textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        content: SizedBox(
          width: 400,
          child: GridView.builder(
            shrinkWrap: true,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16
            ),
            itemCount: robotSeeds.length,
            itemBuilder: (context, index) {
              String url = 'https://api.dicebear.com/7.x/bottts/png?seed=${robotSeeds[index]}';
              bool isSelected = _avatarUrl == url;

              return InkWell(
                onTap: () {
                  setState(() => _avatarUrl = url);
                  Navigator.pop(ctx);
                },
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: isSelected ? const Color(0xFFFF007F) : Colors.transparent, width: 3),
                  ),
                  child: CircleAvatar(
                    backgroundColor: const Color(0xFF1E1E1E),
                    backgroundImage: NetworkImage(url),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // 1. LẤY MÀU CHO KHUNG CƠ BẢN VÀ KHUNG PREMIUM
    Color? currentBorderColor = borderColors[_equippedBorder];
    Gradient? currentGradient = premiumBorders[_equippedBorder];

    // Fallback an toàn nếu lỗi
    if (currentBorderColor == null && currentGradient == null) {
      currentBorderColor = const Color(0xFFFF007F);
    }

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      appBar: AppBar(
        title: const Text('MY PROFILE', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 2)),
        actions: [
          IconButton(
            icon: const Icon(Icons.storefront, color: Color(0xFF00E676), size: 28),
            tooltip: 'Reward Shop',
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RewardShopScreen())).then((_) => _loadUserProfile()),
          ),
          const SizedBox(width: 8),
        ],
      ),
      drawer: const AppDrawer(),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFFFF007F)))
          : SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Stack(
                      alignment: Alignment.bottomRight,
                      children: [
                        // 2. KHUNG AVATAR ĐÃ ĐƯỢC NÂNG CẤP HỖ TRỢ GRADIENT LẤP LÁNH
                        Container(
                          width: 120, height: 120,
                          padding: EdgeInsets.all(currentGradient != null ? 4.0 : 0),
                          decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: currentGradient, // Nếu là premium sẽ có dải màu
                              color: const Color(0xFF1E1E1E), // Nếu là cơ bản thì lấy màu nền
                              border: currentGradient == null ? Border.all(color: currentBorderColor!, width: 3) : null,
                              boxShadow: [
                                BoxShadow(
                                    color: currentGradient != null ? currentGradient.colors.first.withOpacity(0.5) : currentBorderColor!.withOpacity(0.3),
                                    blurRadius: 20
                                )
                              ]
                          ),
                          child: Container(
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: Color(0xFF151515), // Viền đen phụ che nền
                            ),
                            child: ClipOval(
                                child: _avatarUrl.isNotEmpty
                                    ? Image.network(_avatarUrl, fit: BoxFit.cover, errorBuilder: (c, e, s) => const Icon(Icons.person, size: 60, color: Colors.white54))
                                    : const Icon(Icons.person, size: 60, color: Colors.white54)
                            ),
                          ),
                        ),

                        // Nút chỉnh sửa Avatar cũng tự đổi màu theo khung
                        InkWell(
                          onTap: _showAvatarPicker,
                          child: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                  color: const Color(0xFF151515),
                                  shape: BoxShape.circle,
                                  border: Border.all(color: currentGradient != null ? currentGradient.colors.first : currentBorderColor!, width: 2)
                              ),
                              child: Icon(Icons.edit, color: currentGradient != null ? currentGradient.colors.first : currentBorderColor, size: 20)
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // DANH HIỆU SHOP CỦA BẠN (GIỮ NGUYÊN)
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                      decoration: BoxDecoration(color: const Color(0xFFD500F9).withOpacity(0.2), borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFFD500F9))),
                      child: Text(_equippedTitle, style: const TextStyle(color: Color(0xFFD500F9), fontWeight: FontWeight.bold, fontSize: 12)),
                    ),
                  ),
                  const SizedBox(height: 8),

                  Center(child: Text(currentUser?.email ?? '', style: const TextStyle(color: Colors.white54, fontSize: 16))),
                  const SizedBox(height: 16),

                  // TÍCH HỢP ĐIỂM SỐ SHOP VÀ XP GIAI ĐOẠN 3
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(color: const Color(0xFFFFD600).withOpacity(0.2), borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFFFFD600))),
                        child: Text('🪙 $_totalScore Pts', style: const TextStyle(color: Color(0xFFFFD600), fontWeight: FontWeight.bold, fontSize: 16)),
                      ),
                      const SizedBox(width: 16),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(color: const Color(0xFF00B0FF).withOpacity(0.2), borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFF00B0FF))),
                        child: Text('⚔️ $_xp XP ($_xpTitle)', style: const TextStyle(color: Color(0xFF00B0FF), fontWeight: FontWeight.bold, fontSize: 16)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 40),

                  const Text('Full Name', style: TextStyle(color: Colors.white70, fontSize: 14)),
                  const SizedBox(height: 8),
                  TextField(controller: _nameController, style: const TextStyle(color: Colors.white), decoration: const InputDecoration(prefixIcon: Icon(Icons.person_outline, color: Colors.white54))),
                  const SizedBox(height: 32),

                  const Text('Your Interests', style: TextStyle(color: Colors.white70, fontSize: 14)),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10.0, runSpacing: 10.0,
                    children: _availableHobbies.map((hobby) {
                      final isSelected = _selectedHobbies.contains(hobby);
                      return FilterChip(
                        label: Text(hobby, style: TextStyle(color: isSelected ? Colors.white : Colors.white70)),
                        selected: isSelected,
                        onSelected: (bool selected) => setState(() { selected ? _selectedHobbies.add(hobby) : _selectedHobbies.remove(hobby); }),
                        backgroundColor: const Color(0xFF1E1E1E), selectedColor: const Color(0xFF00B0FF).withOpacity(0.3), checkmarkColor: const Color(0xFF00B0FF),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: isSelected ? const Color(0xFF00B0FF) : Colors.transparent)),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 40),

                  const Text('My Achievements', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 16),

                  // DANH SÁCH HUY HIỆU (GIỮ NGUYÊN HOÀN TOÀN)
                  GridView.builder(
                    physics: const NeverScrollableScrollPhysics(),
                    shrinkWrap: true,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2, childAspectRatio: 2.5, crossAxisSpacing: 16, mainAxisSpacing: 16
                    ),
                    itemCount: badgeDefs.length,
                    itemBuilder: (context, index) {
                      String badgeId = badgeDefs.keys.elementAt(index);
                      Map<String, dynamic> badge = badgeDefs[badgeId]!;
                      bool isEarned = _unlockedBadges.contains(badgeId);
                      Color bColor = badge['color'];

                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: isEarned ? bColor.withOpacity(0.1) : const Color(0xFF1E1E1E),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: isEarned ? bColor.withOpacity(0.5) : Colors.white10),
                          boxShadow: isEarned ? [BoxShadow(color: bColor.withOpacity(0.1), blurRadius: 10)] : [],
                        ),
                        child: Row(
                          children: [
                            Icon(isEarned ? badge['icon'] : Icons.lock, color: isEarned ? bColor : Colors.white24, size: 28),
                            const SizedBox(width: 8),
                            Expanded(child: Text(badge['name'], style: TextStyle(color: isEarned ? Colors.white : Colors.white38, fontSize: 13, fontWeight: FontWeight.bold))),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 40),

                  NeonButton(text: 'SAVE CHANGES', onPressed: _updateProfile),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}