import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../services/firestore_service.dart';
import '../../widgets/app_drawer.dart';

class LeaderboardScreen extends StatefulWidget {
  const LeaderboardScreen({super.key});

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  final ScrollController _scrollController = ScrollController();
  final String? _currentUserId = FirebaseAuth.instance.currentUser?.uid;

  List<DocumentSnapshot> _users = [];
  bool _isLoading = true;
  bool _hasMore = true;
  DocumentSnapshot? _lastDocument;
  final int _limit = 20;

  @override
  void initState() {
    super.initState();
    _fetchLeaderboard();

    _scrollController.addListener(() {
      if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200) {
        if (!_isLoading && _hasMore) {
          _fetchLeaderboard();
        }
      }
    });
  }

  Future<void> _fetchLeaderboard() async {
    if (!_hasMore) return;

    if (_users.isNotEmpty) {
      setState(() => _isLoading = true);
    }

    try {
      // Gọi hàm lấy Leaderboard phân trang cũ của bạn (Hãy đảm bảo FirestoreService sắp xếp theo 'xp' nhé)
      final snapshot = await _firestoreService.getPaginatedLeaderboard(
        limit: _limit,
        lastDocument: _lastDocument,
      );

      if (snapshot.docs.length < _limit) {
        _hasMore = false;
      }

      if (snapshot.docs.isNotEmpty) {
        _lastDocument = snapshot.docs.last;
      }

      if (mounted) {
        setState(() {
          _users.addAll(snapshot.docs);
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasMore = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Không thể tải Bảng xếp hạng. Vui lòng thử lại! ($e)')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: const AppDrawer(),
      appBar: AppBar(
        title: const Text('LEADERBOARD', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 2)),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: _users.isEmpty && _isLoading
                ? const Center(child: CircularProgressIndicator(color: Color(0xFFFF9100)))
                : _users.isEmpty && !_isLoading
                ? const Center(child: Text('Chưa có dữ liệu xếp hạng.', style: TextStyle(color: Colors.white54, fontSize: 18)))
                : Column(
              children: [
                if (_users.length >= 3) _buildTopThree(),
                if (_users.length >= 3)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                    child: Divider(color: Colors.white12),
                  ),
                Expanded(
                  child: ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: _users.length + (_isLoading && _users.isNotEmpty ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == _users.length) {
                        return const Padding(
                          padding: EdgeInsets.all(16.0),
                          child: Center(child: CircularProgressIndicator(color: Color(0xFFFF9100))),
                        );
                      }

                      if (index < 3 && _users.length >= 3) return const SizedBox.shrink();

                      final userData = _users[index].data() as Map<String, dynamic>;
                      return _buildUserTile(index + 1, userData);
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopThree() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          _buildPodiumItem(_users[1].data() as Map<String, dynamic>, 2, const Color(0xFFC0C0C0), 80),
          _buildPodiumItem(_users[0].data() as Map<String, dynamic>, 1, const Color(0xFFFFD700), 100),
          _buildPodiumItem(_users[2].data() as Map<String, dynamic>, 3, const Color(0xFFCD7F32), 70),
        ],
      ),
    );
  }

  Widget _buildPodiumItem(Map<String, dynamic> data, int rank, Color medalColor, double size) {
    bool isMe = data['uid'] == _currentUserId;
    String avatarUrl = data['avatar_url'] ?? '';
    String title = data['title'] ?? 'Novice'; // Lấy thêm Title Giai đoạn 3

    return Column(
      children: [
        Stack(
          alignment: Alignment.topRight,
          children: [
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: isMe ? const Color(0xFFFF9100) : medalColor, width: isMe ? 4 : 3),
                boxShadow: [
                  BoxShadow(
                      color: (isMe ? const Color(0xFFFF9100) : medalColor).withOpacity(isMe ? 0.6 : 0.3),
                      blurRadius: isMe ? 25 : 15
                  )
                ],
              ),
              child: CircleAvatar(
                backgroundColor: const Color(0xFF1E1E1E),
                backgroundImage: avatarUrl.isNotEmpty ? NetworkImage(avatarUrl) : null,
                child: avatarUrl.isEmpty ? const Icon(Icons.person, color: Colors.white, size: 40) : null,
              ),
            ),
            CircleAvatar(
              radius: 14,
              backgroundColor: isMe ? const Color(0xFFFF9100) : medalColor,
              child: Text('$rank', style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          (data['full_name'] ?? 'Unknown') + (isMe ? ' (You)' : ''),
          style: TextStyle(color: isMe ? const Color(0xFFFF9100) : Colors.white, fontWeight: FontWeight.bold),
        ),
        // HIỂN THỊ TITLE VÀ XP THAY VÌ SCORE
        Text(title, style: const TextStyle(color: Colors.white54, fontSize: 11, fontStyle: FontStyle.italic)),
        Text(
          '${data['xp'] ?? 0} XP',
          style: TextStyle(color: isMe ? const Color(0xFFFF9100) : medalColor, fontSize: 13, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }

  Widget _buildUserTile(int rank, Map<String, dynamic> data) {
    bool isMe = data['uid'] == _currentUserId;
    String avatarUrl = data['avatar_url'] ?? '';
    String title = data['title'] ?? 'Novice'; // Lấy Title

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isMe ? const Color(0xFFFF9100).withOpacity(0.1) : const Color(0xFF151515),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isMe ? const Color(0xFFFF9100) : Colors.white.withOpacity(0.05),
          width: isMe ? 2 : 1,
        ),
        boxShadow: isMe ? [BoxShadow(color: const Color(0xFFFF9100).withOpacity(0.15), blurRadius: 10, spreadRadius: 1)] : [],
      ),
      child: Row(
        children: [
          SizedBox(
            width: 30,
            child: Text('$rank', style: TextStyle(color: isMe ? const Color(0xFFFF9100) : Colors.white54, fontWeight: FontWeight.bold)),
          ),
          CircleAvatar(
            backgroundColor: isMe ? const Color(0xFFFF9100).withOpacity(0.2) : Colors.white10,
            backgroundImage: avatarUrl.isNotEmpty ? NetworkImage(avatarUrl) : null,
            child: avatarUrl.isEmpty ? Icon(Icons.person, color: isMe ? const Color(0xFFFF9100) : Colors.white70, size: 20) : null,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  (data['full_name'] ?? 'Unknown') + (isMe ? ' (You)' : ''),
                  style: TextStyle(color: isMe ? const Color(0xFFFF9100) : Colors.white, fontWeight: FontWeight.bold),
                ),
                Text(title, style: const TextStyle(color: Colors.white54, fontSize: 12)),
              ],
            ),
          ),
          Text(
            '${data['xp'] ?? 0}',
            style: const TextStyle(color: Color(0xFFFF9100), fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(width: 4),
          const Text('XP', style: TextStyle(color: Colors.white38, fontSize: 12)),
        ],
      ),
    );
  }
}