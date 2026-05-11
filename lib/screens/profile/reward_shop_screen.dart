import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../services/firestore_service.dart';
import '../../widgets/neon_toast.dart';
import '../../widgets/app_drawer.dart';

class RewardShopScreen extends StatefulWidget {
  const RewardShopScreen({super.key});

  @override
  State<RewardShopScreen> createState() => _RewardShopScreenState();
}

class _RewardShopScreenState extends State<RewardShopScreen> {
  final String? uid = FirebaseAuth.instance.currentUser?.uid;

  int currentXpScore = 0; // Điểm học tập
  int currentXuCoin = 0;  // Xu nạp

  List<dynamic> ownedBorders = ['default'];
  List<dynamic> ownedTitles = ['Novice Learner'];
  String equippedBorder = 'default';
  String equippedTitle = 'Novice Learner';
  bool _isLoading = true;

  // --- 1. KHUNG PREMIUM CAO CẤP (MUA BẰNG XU NẠP) ---
  final List<Map<String, dynamic>> premiumFrames = [
    {
      "id": "gold_legend", "name": "Gold Legend", "cost": 100, "currency": "Xu",
      "gradient": const LinearGradient(colors: [Color(0xFFFFD700), Color(0xFFFF8C00)], begin: Alignment.topLeft, end: Alignment.bottomRight)
    },
    {
      "id": "galaxy_deep", "name": "Galaxy Deep", "cost": 200, "currency": "Xu",
      "gradient": const LinearGradient(colors: [Color(0xFF651FFF), Color(0xFF00E5FF)], begin: Alignment.topRight, end: Alignment.bottomLeft)
    },
    {
      "id": "blood_dragon", "name": "Blood Dragon", "cost": 300, "currency": "Xu",
      "gradient": const LinearGradient(colors: [Color(0xFFFF1744), Color(0xFFD50000)], begin: Alignment.bottomCenter, end: Alignment.topCenter)
    },
    {
      "id": "rainbow_unicorn", "name": "Rainbow Magic", "cost": 500, "currency": "Xu",
      "gradient": const SweepGradient(colors: [Colors.red, Colors.orange, Colors.yellow, Colors.green, Colors.blue, Colors.purple])
    },
  ];

  // --- 2. KHUNG CƠ BẢN (MUA BẰNG ĐIỂM XP) ---
  final List<Map<String, dynamic>> basicBorders = [
    {'id': 'neon_blue', 'name': 'Neon Blue Aura', 'cost': 2500, 'color': const Color(0xFF00B0FF), "currency": "XP"},
    {'id': 'cyber_pink', 'name': 'Cyber Pink', 'cost': 5000, 'color': const Color(0xFFFF007F), "currency": "XP"},
    {'id': 'toxic_green', 'name': 'Toxic Green', 'cost': 12000, 'color': const Color(0xFF00E676), "currency": "XP"},
  ];

  // --- 3. DANH HIỆU (MUA BẰNG ĐIỂM XP) ---
  final List<Map<String, dynamic>> shopTitles = [
    {'id': 'Grammar Hacker', 'name': 'Grammar Hacker', 'cost': 1500, "currency": "XP"},
    {'id': 'Vocab Master', 'name': 'Vocab Master', 'cost': 4000, "currency": "XP"},
    {'id': 'AI Conqueror', 'name': 'AI Conqueror', 'cost': 8000, "currency": "XP"},
    {'id': 'Relentless Scholar', 'name': 'Relentless Scholar', 'cost': 20000, "currency": "XP"},
    {'id': 'The Unstoppable', 'name': 'The Unstoppable', 'cost': 45000, "currency": "XP"},
    {'id': 'God of Fluency', 'name': 'God of Fluency', 'cost': 99999, "currency": "XP"},
  ];

  @override
  void initState() {
    super.initState();
    _loadShopData();
  }

  Future<void> _loadShopData() async {
    if (uid == null) return;
    final doc = await FirestoreService().getUserProfile(uid!);
    if (doc.exists && mounted) {
      final data = doc.data() as Map<String, dynamic>;
      setState(() {
        currentXpScore = data['total_score'] ?? 0;
        currentXuCoin = data['xu_coin'] ?? 0; // Tải thêm Xu nạp

        // Gộp cả 2 loại khung vào mảng ownedBorders (dùng chung trường unlocked_frames)
        ownedBorders = data['unlocked_frames'] ?? ['default'];
        ownedTitles = data['owned_title'] ?? ['Novice Learner'];

        equippedBorder = data['equipped_frame'] ?? 'default';
        equippedTitle = data['equipped_title'] ?? 'Novice Learner';
        _isLoading = false;
      });
    }
  }

  // WIDGET HIỂN THỊ TRÊN CÙNG: SỐ DƯ
  Widget _buildBalanceCard(String title, String value, Color color, IconData icon) {
    return Column(
      children: [
        Text(title, style: const TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Row(
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(width: 6),
            Text(value, style: TextStyle(color: color, fontSize: 24, fontWeight: FontWeight.bold)),
          ],
        )
      ],
    );
  }

  Future<void> _handleUnequip(String type) async {
    if (uid == null) return;

    String defaultId = type == 'border' ? 'default' : 'Novice Learner';

    if (type == 'border') {
      await FirebaseFirestore.instance.collection('users').doc(uid).update({'equipped_frame': defaultId});
    } else {
      await FirestoreService().equipItem(uid!, type, defaultId);
    }

    showNeonToast(context, 'Unequipped successfully!', isSuccess: true);
    _loadShopData();
  }

  Future<void> _handlePurchase(String type, Map<String, dynamic> item) async {
    if (uid == null) return;

    String itemId = item['id'];
    int cost = item['cost'];
    String currency = item['currency'];

    bool isOwned = type == 'border' ? ownedBorders.contains(itemId) : ownedTitles.contains(itemId);
    bool isEquipped = type == 'border' ? equippedBorder == itemId : equippedTitle == itemId;

    if (isEquipped) return;

    if (isOwned) {
      // ĐÃ SỞ HỮU -> TRANG BỊ
      if (type == 'border') {
        await FirebaseFirestore.instance.collection('users').doc(uid).update({'equipped_frame': itemId});
      } else {
        await FirestoreService().equipItem(uid!, type, itemId);
      }
      showNeonToast(context, 'Equipped successfully!', isSuccess: true);
      _loadShopData();
    } else {
      // CHƯA MUA -> KIỂM TRA TIỀN & THANH TOÁN
      if (currency == 'Xu') {
        if (currentXuCoin < cost) {
          showNeonToast(context, 'Bạn không đủ Xu!', isSuccess: false);
          return;
        }
        // Trừ Xu và thêm vào túi đồ
        await FirebaseFirestore.instance.collection('users').doc(uid).update({
          'xu_coin': currentXuCoin - cost,
          'unlocked_frames': FieldValue.arrayUnion([itemId]),
          'equipped_frame': itemId
        });
      } else if (currency == 'XP') {
        if (currentXpScore < cost) {
          showNeonToast(context, 'Bạn không đủ XP!', isSuccess: false);
          return;
        }
        // Trừ XP
        if (type == 'border') {
          await FirebaseFirestore.instance.collection('users').doc(uid).update({
            'total_score': currentXpScore - cost,
            'unlocked_frames': FieldValue.arrayUnion([itemId]),
            'equipped_frame': itemId
          });
        } else {
          bool success = await FirestoreService().purchaseItem(uid!, cost, type, itemId);
          if (success) await FirestoreService().equipItem(uid!, type, itemId);
        }
      }

      showNeonToast(context, 'Purchase successful!', isSuccess: true);
      _loadShopData();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('REWARD SHOP', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.5, color: Color(0xFFFFD700))),
        backgroundColor: const Color(0xFF151515),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFFD500F9)))
          : Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800), // Responsive
          child: Column(
            children: [
              // --- THANH HIỂN THỊ SỐ DƯ (XU & XP) ---
              Container(
                padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                decoration: const BoxDecoration(
                  color: Color(0xFF151515),
                  border: Border(bottom: BorderSide(color: Colors.white10)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _buildBalanceCard("ĐIỂM XP", "$currentXpScore", const Color(0xFF00E676), Icons.star),
                    Container(width: 1, height: 40, color: Colors.white24), // Dấu gạch dọc
                    _buildBalanceCard("TIỀN XU", "$currentXuCoin", const Color(0xFFFFD700), Icons.toll),
                  ],
                ),
              ),

              // --- DANH SÁCH VẬT PHẨM ---
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(24),
                  physics: const BouncingScrollPhysics(),
                  children: [
                    // --- 1. KHUNG PREMIUM CAO CẤP ---
                    const Text('PREMIUM FRAMES (Dùng Xu Nạp)', style: TextStyle(color: Color(0xFFFFD700), fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 16),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2, childAspectRatio: 0.8, crossAxisSpacing: 16, mainAxisSpacing: 16,
                      ),
                      itemCount: premiumFrames.length,
                      itemBuilder: (context, index) {
                        return _buildPremiumFrameCard(premiumFrames[index], ownedBorders.contains(premiumFrames[index]['id']), equippedBorder == premiumFrames[index]['id']);
                      },
                    ),

                    const SizedBox(height: 48),

                    // --- 2. KHUNG CƠ BẢN ---
                    const Text('BASIC BORDERS (Dùng XP)', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 16),
                    _buildUnequipButton('border', equippedBorder == 'default'),
                    const SizedBox(height: 12),
                    ...basicBorders.map((b) => _buildShopItem('border', b, ownedBorders.contains(b['id']), equippedBorder == b['id'])),

                    const SizedBox(height: 48),

                    // --- 3. DANH HIỆU ---
                    const Text('TITLES (Dùng XP)', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 16),
                    _buildUnequipButton('title', equippedTitle == 'Novice Learner'),
                    const SizedBox(height: 12),
                    ...shopTitles.map((t) => _buildShopItem('title', t, ownedTitles.contains(t['id']), equippedTitle == t['id'])),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // NÚT UNEQUIP
  Widget _buildUnequipButton(String type, bool isAlreadyDefault) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E1E),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white10),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(type == 'border' ? 'Default Border' : 'Default Title', style: const TextStyle(color: Colors.white54, fontSize: 14)),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: isAlreadyDefault ? Colors.transparent : Colors.white12,
              side: isAlreadyDefault ? const BorderSide(color: Colors.white24) : null,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
            ),
            onPressed: isAlreadyDefault ? null : () => _handleUnequip(type),
            child: Text(
              isAlreadyDefault ? 'EQUIPPED' : 'UNEQUIP',
              style: TextStyle(color: isAlreadyDefault ? Colors.white54 : Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
            ),
          )
        ],
      ),
    );
  }

  // WIDGET: THẺ KHUNG CAO CẤP DẠNG LƯỚI (GRADIENT RỰC RỠ)
  Widget _buildPremiumFrameCard(Map<String, dynamic> item, bool isOwned, bool isEquipped) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E1E),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isEquipped ? const Color(0xFFFFD700) : Colors.white10, width: isEquipped ? 2 : 1),
        boxShadow: isEquipped ? [BoxShadow(color: const Color(0xFFFFD700).withOpacity(0.3), blurRadius: 15, spreadRadius: 2)] : [],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: item['gradient'], // Hiệu ứng lấp lánh rực rỡ
              boxShadow: [BoxShadow(color: (item['gradient'] as Gradient).colors.first.withOpacity(0.5), blurRadius: 10)],
            ),
            child: const CircleAvatar(
              radius: 30,
              backgroundColor: Color(0xFF151515),
              child: Icon(Icons.person, color: Colors.white54, size: 30),
            ),
          ),
          const SizedBox(height: 16),
          Text(item['name'], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
          const SizedBox(height: 8),

          if (!isOwned)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.toll, color: Color(0xFFFFD700), size: 16),
                const SizedBox(width: 4),
                Text("${item['cost']}", style: const TextStyle(color: Color(0xFFFFD700), fontWeight: FontWeight.bold, fontSize: 16)),
              ],
            )
          else
          // Sửa "ĐANG DÙNG" và "ĐÃ SỞ HỮU" thành tiếng Anh
            Text(isEquipped ? "EQUIPPED" : "OWNED", style: const TextStyle(color: Color(0xFFFFD700), fontWeight: FontWeight.bold, fontSize: 12)),

          const SizedBox(height: 12),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: isOwned ? (isEquipped ? Colors.transparent : Colors.white10) : const Color(0xFFFFD700),
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: isEquipped ? const BorderSide(color: Color(0xFFFFD700)) : BorderSide.none),
            ),
            onPressed: isEquipped ? null : () => _handlePurchase('border', item),
            child: Text(
              // Sửa "ĐANG DÙNG", "TRANG BỊ", "MUA XU" thành tiếng Anh
              isOwned ? (isEquipped ? "EQUIPPED" : "EQUIP") : "BUY",
              style: TextStyle(color: isOwned ? (isEquipped ? const Color(0xFFFFD700) : Colors.white) : Colors.black, fontWeight: FontWeight.bold, fontSize: 12),
            ),
          )
        ],
      ),
    );
  }

  // WIDGET: THẺ CƠ BẢN VÀ DANH HIỆU DẠNG HÀNG NGANG
  Widget _buildShopItem(String type, Map<String, dynamic> item, bool isOwned, bool isEquipped) {
    Color currencyColor = type == 'border' ? const Color(0xFF00B0FF) : const Color(0xFFD500F9);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF151515),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isEquipped ? const Color(0xFF00E676) : Colors.white10, width: isEquipped ? 2 : 1),
      ),
      child: Row(
        children: [
          if (type == 'border')
            Container(
              width: 40, height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: item['color'], width: 3),
                boxShadow: isEquipped ? [BoxShadow(color: item['color'].withOpacity(0.5), blurRadius: 10)] : [],
              ),
            )
          else
            const Icon(Icons.badge, color: Color(0xFFD500F9), size: 32),

          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item['name'], style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                if (!isOwned)
                  Row(
                    children: [
                      const Icon(Icons.star, color: Color(0xFF00E676), size: 14),
                      const SizedBox(width: 4),
                      Text('${item['cost']} XP', style: const TextStyle(color: Color(0xFF00E676), fontSize: 12, fontWeight: FontWeight.bold)),
                    ],
                  ),
              ],
            ),
          ),

          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: isEquipped ? Colors.transparent : (isOwned ? currencyColor : const Color(0xFF00E676)),
              side: isEquipped ? const BorderSide(color: Color(0xFF00E676)) : null,
            ),
            onPressed: isEquipped ? null : () => _handlePurchase(type, item),
            child: Text(
              isEquipped ? 'EQUIPPED' : (isOwned ? 'EQUIP' : 'BUY XP'),
              style: TextStyle(color: isEquipped ? const Color(0xFF00E676) : Colors.black, fontWeight: FontWeight.bold),
            ),
          )
        ],
      ),
    );
  }
}