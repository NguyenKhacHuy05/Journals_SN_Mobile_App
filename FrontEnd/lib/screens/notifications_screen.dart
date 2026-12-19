import 'dart:convert';
import 'package:flutter/material.dart';
import '../services/api_service.dart';
import 'journal_detail_screen.dart';
import 'public_profile_screen.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _apiService = ApiService();
  List<dynamic> _notifications = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    setState(() => _isLoading = true);
    final res = await _apiService.getNotifications();
    if (!mounted) return;
    setState(() {
      _notifications =
          (res is Map && res['data'] is List) ? res['data'] : [];
      _isLoading = false;
    });
  }

  Future<void> _markAllRead() async {
    await _apiService.markAllNotificationsRead();
    if (!mounted) return;
    setState(() {
      for (final n in _notifications) {
        n['is_read'] = true;
      }
    });
  }

  Future<void> _onTapNotification(Map<String, dynamic> notif) async {
    if (notif['is_read'] != true) {
      _apiService.markNotificationRead(notif['id']);
      setState(() => notif['is_read'] = true);
    }

    final String type = notif['type'] ?? '';
    final int? journalId = notif['journal_id'];
    final actor = notif['actor'] as Map<String, dynamic>? ?? {};

    if (type == 'follow') {
      if (actor['id'] != null) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PublicProfileScreen(
              userId: actor['id'],
              initialUsername: actor['username'] ?? 'Thành viên',
              initialAvatar: actor['avatar'],
            ),
          ),
        );
      }
    } else if (journalId != null) {
      // Mở chi tiết nhật ký khi được thích, bình luận hoặc người đang follow đăng bài
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => JournalDetailScreen(
            initialJournal: {
              'id': journalId,
              'title': 'Đang tải nhật ký...',
              'author': actor,
            },
          ),
        ),
      );
    }
  }

  ImageProvider _resolveAvatar(dynamic avatarData, String username) {
    final str = (avatarData ?? '').toString();
    if (str.startsWith('http') || str.startsWith('/uploads/')) {
      return NetworkImage(ApiService.resolveImageUrl(str));
    }
    if (str.isNotEmpty) {
      try {
        final b64 = str.contains(',') ? str.split(',').last : str;
        return MemoryImage(base64Decode(b64));
      } catch (_) {}
    }
    return NetworkImage(
      'https://ui-avatars.com/api/?name=${Uri.encodeComponent(username)}&background=0284C7&color=fff&size=128',
    );
  }

  Widget _buildTypeBadge(String type) {
    IconData icon;
    Color color;

    switch (type) {
      case 'like':
        icon = Icons.favorite_rounded;
        color = Colors.pinkAccent;
        break;
      case 'comment':
        icon = Icons.chat_bubble_rounded;
        color = const Color(0xFF38BDF8);
        break;
      case 'follow':
        icon = Icons.person_add_alt_1_rounded;
        color = const Color(0xFF34D399);
        break;
      case 'new_post':
      default:
        icon = Icons.auto_stories_rounded;
        color = const Color(0xFFFBBF24);
        break;
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFF0F172A), width: 1.5),
      ),
      child: Icon(icon, size: 11, color: const Color(0xFF0F172A)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool hasUnread = _notifications.any((n) => n['is_read'] != true);

    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F172A),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              color: Colors.white),
          onPressed: () => Navigator.pop(context, true),
        ),
        title: const Text(
          'Thông báo',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        actions: [
          if (hasUnread)
            TextButton.icon(
              onPressed: _markAllRead,
              icon: const Icon(Icons.done_all_rounded,
                  size: 18, color: Color(0xFF34D399)),
              label: const Text(
                'Đọc tất cả',
                style: TextStyle(
                  color: Color(0xFF34D399),
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          const SizedBox(width: 6),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadNotifications,
        color: const Color(0xFF34D399),
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(color: Color(0xFF34D399)),
              )
            : _notifications.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(32),
                    children: [
                      const SizedBox(height: 80),
                      Icon(Icons.notifications_none_rounded,
                          size: 64, color: Colors.white.withOpacity(0.35)),
                      const SizedBox(height: 14),
                      Text(
                        'Chưa có thông báo nào',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.85),
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Khi có người thích, bình luận bài viết, theo dõi bạn hoặc tác giả bạn theo dõi đăng bài mới, thông báo sẽ hiện tại đây.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.6),
                          fontSize: 13.5,
                          height: 1.4,
                        ),
                      ),
                    ],
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    itemCount: _notifications.length,
                    itemBuilder: (_, idx) {
                      final n = Map<String, dynamic>.from(_notifications[idx]);
                      final bool isRead = n['is_read'] == true;
                      final actor =
                          n['actor'] as Map<String, dynamic>? ?? {};
                      final actorName = actor['username'] ?? 'Thành viên';

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Material(
                          color: isRead
                              ? Colors.white.withOpacity(0.06)
                              : const Color(0xFF38BDF8).withOpacity(0.14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                            side: BorderSide(
                              color: isRead
                                  ? Colors.white.withOpacity(0.12)
                                  : const Color(0xFF38BDF8).withOpacity(0.4),
                            ),
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(18),
                            onTap: () => _onTapNotification(n),
                            child: Padding(
                              padding: const EdgeInsets.all(13),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      CircleAvatar(
                                        radius: 22,
                                        backgroundImage: _resolveAvatar(
                                          actor['avatar'],
                                          actorName,
                                        ),
                                      ),
                                      Positioned(
                                        right: -2,
                                        bottom: -2,
                                        child: _buildTypeBadge(n['type'] ?? ''),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          n['message'] ?? '',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 13.8,
                                            fontWeight: isRead
                                                ? FontWeight.normal
                                                : FontWeight.w600,
                                            height: 1.35,
                                          ),
                                        ),
                                        const SizedBox(height: 5),
                                        Text(
                                          n['created_at'] ?? '',
                                          style: TextStyle(
                                            color:
                                                Colors.white.withOpacity(0.5),
                                            fontSize: 11.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (!isRead)
                                    Container(
                                      width: 9,
                                      height: 9,
                                      margin: const EdgeInsets.only(
                                          top: 6, left: 6),
                                      decoration: const BoxDecoration(
                                        color: Color(0xFF38BDF8),
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
      ),
    );
  }
}