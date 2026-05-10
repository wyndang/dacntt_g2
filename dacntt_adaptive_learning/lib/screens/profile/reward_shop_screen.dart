import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../services/firestore_service.dart';
import '../../widgets/neon_toast.dart';

class RewardShopScreen extends StatefulWidget {
  const RewardShopScreen({super.key});

  @override
  State<RewardShopScreen> createState() => _RewardShopScreenState();
}

class _RewardShopScreenState extends State<RewardShopScreen> {
  int currentScore = 0;
  List<dynamic> ownedBorders = ['default'];
  List<dynamic> ownedTitles = ['Novice Learner'];
  String equippedBorder = 'default';
  String equippedTitle = 'Novice Learner';
  bool _isLoading = true;

  // ĐÃ CÂN BẰNG LẠI GIÁ TIỀN VÀ THÊM VẬT PHẨM CAO CẤP
  final List<Map<String, dynamic>> shopBorders = [
    {'id': 'neon_blue', 'name': 'Neon Blue Aura', 'cost': 2500, 'color': const Color(0xFF00B0FF)},
    {'id': 'cyber_pink', 'name': 'Cyber Pink', 'cost': 5000, 'color': const Color(0xFFFF007F)},
    {'id': 'toxic_green', 'name': 'Toxic Green', 'cost': 12000, 'color': const Color(0xFF00E676)}, // MỚI
    {'id': 'blood_moon', 'name': 'Blood Moon', 'cost': 25000, 'color': const Color(0xFFFF1744)},   // MỚI
    {'id': 'gold_legend', 'name': 'Gold Legend', 'cost': 50000, 'color': const Color(0xFFFFD600)}, // MỚI
    {'id': 'diamond_tier', 'name': 'Diamond Tier', 'cost': 100000, 'color': const Color(0xFFE040FB)},// MỚI
  ];

  final List<Map<String, dynamic>> shopTitles = [
    {'id': 'Grammar Hacker', 'name': 'Grammar Hacker', 'cost': 1500},
    {'id': 'Vocab Master', 'name': 'Vocab Master', 'cost': 4000},
    {'id': 'AI Conqueror', 'name': 'AI Conqueror', 'cost': 8000},
    {'id': 'Relentless Scholar', 'name': 'Relentless Scholar', 'cost': 20000}, // MỚI
    {'id': 'The Unstoppable', 'name': 'The Unstoppable', 'cost': 45000},       // MỚI
    {'id': 'God of Fluency', 'name': 'God of Fluency', 'cost': 99999},         // MỚI
  ];

  @override
  void initState() {
    super.initState();
    _loadShopData();
  }

  Future<void> _loadShopData() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final doc = await FirestoreService().getUserProfile(uid);
    if (doc.exists && mounted) {
      final data = doc.data() as Map<String, dynamic>;
      setState(() {
        currentScore = data['total_score'] ?? 0;
        ownedBorders = data['owned_border'] ?? ['default'];
        ownedTitles = data['owned_title'] ?? ['Novice Learner'];
        equippedBorder = data['equipped_border'] ?? 'default';
        equippedTitle = data['equipped_title'] ?? 'Novice Learner';
        _isLoading = false;
      });
    }
  }

  // HÀM XỬ LÝ GỠ BỎ (UNEQUIP) TRỞ VỀ MẶC ĐỊNH
  Future<void> _handleUnequip(String type) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    String defaultId = type == 'border' ? 'default' : 'Novice Learner';
    await FirestoreService().equipItem(uid, type, defaultId);

    showNeonToast(context, 'Unequipped successfully!', isSuccess: true);
    _loadShopData();
  }

  Future<void> _handlePurchase(String type, Map<String, dynamic> item) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    bool isOwned = type == 'border' ? ownedBorders.contains(item['id']) : ownedTitles.contains(item['id']);
    bool isEquipped = type == 'border' ? equippedBorder == item['id'] : equippedTitle == item['id'];

    if (isEquipped) return;

    if (isOwned) {
      await FirestoreService().equipItem(uid, type, item['id']);
      showNeonToast(context, 'Equipped successfully!', isSuccess: true);
      _loadShopData();
    } else {
      if (currentScore >= item['cost']) {
        bool success = await FirestoreService().purchaseItem(uid, item['cost'], type, item['id']);
        if (success) {
          await FirestoreService().equipItem(uid, type, item['id']);
          showNeonToast(context, 'Purchase successful!', isSuccess: true);
          _loadShopData();
        }
      } else {
        showNeonToast(context, 'Not enough points!', isSuccess: false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      appBar: AppBar(
        title: const Text('REWARD SHOP', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.5)),
        actions: [
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: 16.0),
              child: Text('🪙 $currentScore', style: const TextStyle(color: Color(0xFFFFD600), fontSize: 18, fontWeight: FontWeight.bold)),
            ),
          )
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800), // Responsive
          child: ListView(
            padding: const EdgeInsets.all(24),
            physics: const BouncingScrollPhysics(),
            children: [
              const Text('AVATAR BORDERS', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),

              // NÚT GỠ BỎ BORDER (TRỞ VỀ DEFAULT)
              _buildUnequipButton('border', equippedBorder == 'default'),
              const SizedBox(height: 12),

              ...shopBorders.map((b) => _buildShopItem('border', b, ownedBorders.contains(b['id']), equippedBorder == b['id'])),

              const SizedBox(height: 48),
              const Text('TITLES', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),

              // NÚT GỠ BỎ TITLE (TRỞ VỀ DEFAULT)
              _buildUnequipButton('title', equippedTitle == 'Novice Learner'),
              const SizedBox(height: 12),

              ...shopTitles.map((t) => _buildShopItem('title', t, ownedTitles.contains(t['id']), equippedTitle == t['id'])),
            ],
          ),
        ),
      ),
    );
  }

  // WIDGET NÚT UNEQUIP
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

  Widget _buildShopItem(String type, Map<String, dynamic> item, bool isOwned, bool isEquipped) {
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
                if (!isOwned) Text('Cost: ${item['cost']} 🪙', style: const TextStyle(color: Color(0xFFFFD600), fontSize: 12)),
              ],
            ),
          ),

          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: isEquipped ? Colors.transparent : (isOwned ? const Color(0xFF00B0FF) : const Color(0xFFD500F9)),
              side: isEquipped ? const BorderSide(color: Color(0xFF00E676)) : null,
            ),
            onPressed: isEquipped ? null : () => _handlePurchase(type, item),
            child: Text(
              isEquipped ? 'EQUIPPED' : (isOwned ? 'EQUIP' : 'BUY'),
              style: TextStyle(color: isEquipped ? const Color(0xFF00E676) : Colors.white, fontWeight: FontWeight.bold),
            ),
          )
        ],
      ),
    );
  }
}