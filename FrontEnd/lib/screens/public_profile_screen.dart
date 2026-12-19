import 'dart:convert';
import 'dart:ui';

import 'package:flutter/material.dart';

import '../services/api_service.dart';
import 'chat_screen.dart';
import 'journal_detail_screen.dart';

class PublicProfileScreen extends StatefulWidget {
  final int userId;
  final String initialUsername;
  final dynamic initialAvatar;

  const PublicProfileScreen({
    super.key,
    required this.userId,
    required this.initialUsername,
    this.initialAvatar,
  });

  @override
  State<PublicProfileScreen> createState() => _PublicProfileScreenState();
}

class _PublicProfileScreenState extends State<PublicProfileScreen> {
  final _apiService = ApiService();

  bool _isLoading = true;
  bool _isTogglingFollow = false;
  Map<String, dynamic> _userInfo = {};
  List _journals = [];

  @override
  void initState() {
    super.initState();
    _userInfo = {
      'id': widget.userId,
      'username': widget.initialUsername,
      'avatar': widget.initialAvatar,
      'followers_count': 0,
      'following_count': 0,
      'public_posts_count': 0,
      'is_following': false,
      'is_me': false,
    };
    _loadProfile();
  }

  _loadProfile() async {
    setState(() => _isLoading = true);
    final res = await _apiService.getUserPublicProfile(widget.userId);
    if (!mounted) return;

    if (res is Map && res['success'] == true) {
      setState(() {
        _userInfo = Map<String, dynamic>.from(res['user'] ?? _userInfo);
        _journals = res['journals'] ?? [];
        _isLoading = false;
      });
    } else {
      setState(() => _isLoading = false);
    }
  }

  _handleToggleFollow() async {
    if (_isTogglingFollow) return;
    final bool prevFollowing = _userInfo['is_following'] == true;
    final int prevCount = (_userInfo['followers_count'] ?? 0) as int;

    setState(() {
      _isTogglingFollow = true;
      _userInfo['is_following'] = !prevFollowing;
      _userInfo['followers_count'] = prevFollowing
          ? (prevCount > 0 ? prevCount - 1 : 0)
          : prevCount + 1;
    });

    final res = await _apiService.toggleUserFollow(widget.userId);
    if (!mounted) return;

    setState(() {
      _isTogglingFollow = false;
      if (res is Map && res['success'] == true) {
        _userInfo['is_following'] = res['is_following'] == true;
        _userInfo['followers_count'] =
            res['followers_count'] ?? _userInfo['followers_count'];
      } else {
        _userInfo['is_following'] = prevFollowing;
        _userInfo['followers_count'] = prevCount;
      }
    });
  }

  ImageProvider _getAvatarProvider(dynamic avatarData, String username) {
    if (avatarData != null && avatarData.toString().isNotEmpty) {
      final str = avatarData.toString();
      if (str.startsWith('http') || str.startsWith('/uploads/')) {
        return NetworkImage(ApiService.resolveImageUrl(str));
      }
      try {
        final base64Str = str.contains(',') ? str.split(',').last : str;
        return MemoryImage(base64Decode(base64Str));
      } catch (_) {}
    }
    return NetworkImage(
      'https://ui-avatars.com/api/?name=${Uri.encodeComponent(username)}&background=0284C7&color=fff&size=256',
    );
  }

  @override
  Widget build(BuildContext context) {
    final username = _userInfo['username'] ?? widget.initialUsername;
    final bool isFollowing = _userInfo['is_following'] == true;
    final bool isMe = _userInfo['is_me'] == true;

    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF0F172A),
              Color(0xFF1E1B4B),
              Color(0xFF0F172A),
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Thanh tiêu đề
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.arrow_back_ios_new_rounded,
                          color: Colors.white),
                    ),
                    const Expanded(
                      child: Text(
                        'Trang cá nhân',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              Expanded(
                child: RefreshIndicator(
                  color: const Color(0xFF34D399),
                  onRefresh: () async => await _loadProfile(),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                    children: [
                      // Thẻ thông tin tác giả
                      ClipRRect(
                        borderRadius: BorderRadius.circular(26),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                          child: Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.09),
                              borderRadius: BorderRadius.circular(26),
                              border: Border.all(
                                  color: Colors.white.withOpacity(0.2)),
                            ),
                            child: Column(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(3),
                                  decoration: const BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: LinearGradient(
                                      colors: [
                                        Color(0xFF34D399),
                                        Color(0xFF38BDF8)
                                      ],
                                    ),
                                  ),
                                  child: CircleAvatar(
                                    radius: 42,
                                    backgroundColor: const Color(0xFF0F172A),
                                    backgroundImage: _getAvatarProvider(
                                        _userInfo['avatar'], username),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  username,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 21,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 16),

                                // Hàng chỉ số thống kê
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceEvenly,
                                  children: [
                                    _buildStatItem(
                                      '${_userInfo['public_posts_count'] ?? _journals.length}',
                                      'Bài công khai',
                                    ),
                                    _buildStatItem(
                                      '${_userInfo['followers_count'] ?? 0}',
                                      'Người theo dõi',
                                    ),
                                    _buildStatItem(
                                      '${_userInfo['following_count'] ?? 0}',
                                      'Đang theo dõi',
                                    ),
                                  ],
                                ),

                                if (!_isLoading && isMe) ...[
                                  const SizedBox(height: 14),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 14, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: Colors.white.withOpacity(0.2),
                                      ),
                                    ),
                                    child: const Text(
                                      'Đây là trang cá nhân của bạn',
                                      style: TextStyle(
                                        color: Colors.white70,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],

                                if (!_isLoading && !isMe) ...[
                                  const SizedBox(height: 18),
                                  Row(
                                    children: [
                                      Expanded(
                                        flex: 3,
                                        child: ElevatedButton.icon(
                                          onPressed: _handleToggleFollow,
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: isFollowing
                                                ? Colors.white.withOpacity(0.14)
                                                : const Color(0xFF34D399),
                                            foregroundColor: isFollowing
                                                ? Colors.white
                                                : const Color(0xFF0F172A),
                                            padding: const EdgeInsets.symmetric(
                                                vertical: 12),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(16),
                                              side: BorderSide(
                                                color: isFollowing
                                                    ? Colors.white
                                                        .withOpacity(0.3)
                                                    : Colors.transparent,
                                              ),
                                            ),
                                          ),
                                          icon: Icon(
                                            isFollowing
                                                ? Icons.person_remove_rounded
                                                : Icons
                                                    .person_add_alt_1_rounded,
                                            size: 19,
                                          ),
                                          label: Text(
                                            isFollowing
                                                ? 'Đang theo dõi'
                                                : 'Theo dõi',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 14.5,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        flex: 2,
                                        child: OutlinedButton.icon(
                                          onPressed: () {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (_) => ChatScreen(
                                                  partnerId: widget.userId,
                                                  partnerName: username,
                                                  partnerAvatar:
                                                      _userInfo['avatar'],
                                                ),
                                              ),
                                            );
                                          },
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor:
                                                const Color(0xFF38BDF8),
                                            backgroundColor:
                                                const Color(0xFF38BDF8)
                                                    .withOpacity(0.1),
                                            side: const BorderSide(
                                                color: Color(0xFF38BDF8)),
                                            padding: const EdgeInsets.symmetric(
                                                vertical: 12),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(16),
                                            ),
                                          ),
                                          icon: const Icon(Icons.send_rounded,
                                              size: 17),
                                          label: const Text(
                                            'Nhắn tin',
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 14.5,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),

                      const Text(
                        'Nhật ký đã chia sẻ',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),

                      if (_isLoading)
                        const Padding(
                          padding: EdgeInsets.only(top: 40),
                          child: Center(
                            child: CircularProgressIndicator(
                                color: Color(0xFF34D399)),
                          ),
                        )
                      else if (_journals.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 40),
                          child: Text(
                            'Người dùng này chưa công khai nhật ký nào.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.6),
                              fontSize: 14,
                            ),
                          ),
                        )
                      else
                        ..._journals.map((item) => _buildSimplePostCard(item)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatItem(String value, String label) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            color: Color(0xFF38BDF8),
            fontSize: 19,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withOpacity(0.65),
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  Widget _buildSimplePostCard(dynamic item) {
    final List images = item['images'] ?? [];
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: Colors.white.withOpacity(0.08),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: Colors.white.withOpacity(0.16)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () async {
            final journalData = Map<String, dynamic>.from(item);
            journalData['author'] ??= {
              'id': _userInfo['id'],
              'username': _userInfo['username'] ?? widget.initialUsername,
              'avatar': _userInfo['avatar'] ?? widget.initialAvatar,
            };

            final changed = await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    JournalDetailScreen(initialJournal: journalData),
              ),
            );
            if (changed == true && mounted) {
              _loadProfile();
            }
          },
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      '${item['entry_date'] ?? ''} •${item['mood'] ?? 'Tích cực'}',
                      style: const TextStyle(
                        color: Color(0xFF34D399),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    Icon(Icons.favorite_rounded,
                        size: 14, color: Colors.pinkAccent.shade100),
                    const SizedBox(width: 4),
                    Text(
                      '${item['likes_count'] ?? 0}',
                      style: const TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                    const SizedBox(width: 10),
                    const Icon(Icons.chat_bubble_outline_rounded,
                        size: 14, color: Color(0xFF38BDF8)),
                    const SizedBox(width: 4),
                    Text(
                      '${item['comments_count'] ?? 0}',
                      style: const TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  item['title'] ?? '',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if ((item['content'] ?? '').toString().isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    item['content'],
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.85),
                      fontSize: 13.5,
                      height: 1.4,
                    ),
                  ),
                ],
                if (images.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 110,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: images.length,
                      itemBuilder: (context, idx) {
                        final raw = images[idx].toString();
                        return Container(
                          width: 110,
                          margin: const EdgeInsets.only(right: 8),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: raw.startsWith('/uploads/') ||
                                  raw.startsWith('http')
                              ? Image.network(ApiService.resolveImageUrl(raw),
                                  fit: BoxFit.cover)
                              : Image.memory(
                                  base64Decode(raw.contains(',')
                                      ? raw.split(',').last
                                      : raw),
                                  fit: BoxFit.cover),
                        );
                      },
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}