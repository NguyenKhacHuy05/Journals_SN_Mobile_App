import 'dart:async';
import 'dart:convert';
import 'dart:ui';

import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../widgets/glass_text.dart';
import 'chat_screen.dart';
import 'public_profile_screen.dart';

class ConversationsScreen extends StatefulWidget {
  final bool isEmbedded;
  const ConversationsScreen({super.key, this.isEmbedded = false});

  @override
  State<ConversationsScreen> createState() => _ConversationsScreenState();
}

class _ConversationsScreenState extends State<ConversationsScreen> {
  final _apiService = ApiService();
  final _searchCtrl = TextEditingController();

  List<dynamic> _conversations = [];
  bool _isLoading = true;
  String _activeFilter = 'all'; // 'all' | 'unread' | 'friends'
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _loadConversations();
    _pollTimer = Timer.periodic(const Duration(seconds: 12), (_) {
      _loadConversations(silent: true);
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadConversations({bool silent = false}) async {
    if (!silent && mounted) {
      setState(() => _isLoading = true);
    }
    final res = await _apiService.getConversations();
    if (!mounted) return;
    setState(() {
      if (res is Map && res['success'] == true) {
        _conversations = res['data'] ?? [];
      }
      _isLoading = false;
    });
  }

  ImageProvider _getAvatarProvider(dynamic avatarData, String username) {
    if (avatarData != null && avatarData.toString().isNotEmpty) {
      final str = avatarData.toString();
      if (str.startsWith('http') || str.startsWith('/uploads/')) {
        return NetworkImage(ApiService.resolveImageUrl(str));
      }
      try {
        final b64 = str.contains(',') ? str.split(',').last : str;
        return MemoryImage(base64Decode(b64));
      } catch (_) {}
    }
    return NetworkImage(
      'https://ui-avatars.com/api/?name=${Uri.encodeComponent(username)}&background=0284C7&color=fff&size=128',
    );
  }

  List<dynamic> get _filteredConversations {
    final q = _searchCtrl.text.trim().toLowerCase();
    return _conversations.where((conv) {
      final partner = conv['partner'] ?? {};
      final name = (partner['username'] ?? '').toString().toLowerCase();
      final lastMsg = (conv['last_message'] ?? '').toString().toLowerCase();
      final unread = (conv['unread_count'] ?? 0) as int;
      final isFriend = partner['is_friend'] == true;

      if (_activeFilter == 'unread' && unread <= 0) return false;
      if (_activeFilter == 'friends' && !isFriend) return false;
      if (q.isNotEmpty && !name.contains(q) && !lastMsg.contains(q)) {
        return false;
      }
      return true;
    }).toList();
  }

  void _openNewChatSheet() {
    List<dynamic> friends = [];
    bool loading = true;
    bool fetched = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1E1B4B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          if (!fetched) {
            fetched = true;
            _apiService.getMutualFriends().then((list) {
              if (ctx.mounted) {
                setModalState(() {
                  friends = list is List ? list : [];
                  loading = false;
                });
              }
            });
          }

          return Container(
            height: MediaQuery.of(ctx).size.height * 0.62,
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
              border: Border(
                top: BorderSide(
                  color: Colors.white.withOpacity(0.25),
                  width: 1.5,
                ),
              ),
            ),
            child: Column(
              children: [
                Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Icon(
                      Icons.edit_square,
                      color: Color(0xFF38BDF8),
                      size: 22,
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Cuộc trò chuyện mới',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(
                        Icons.close_rounded,
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
                Divider(color: Colors.white.withOpacity(0.15)),
                Expanded(
                  child: loading
                      ? const Center(
                          child: CircularProgressIndicator(
                            color: Color(0xFF38BDF8),
                          ),
                        )
                      : friends.isEmpty
                          ? Center(
                              child: Text(
                                'Bạn chưa có bạn bè (theo dõi lẫn nhau).\nHãy vào Cộng đồng hoặc Hồ sơ người dùng để nhắn tin!',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.65),
                                  fontSize: 13.5,
                                  height: 1.45,
                                ),
                              ),
                            )
                          : ListView.builder(
                              itemCount: friends.length,
                              itemBuilder: (context, idx) {
                                final f = friends[idx];
                                final uname = f['username'] ?? 'Thành viên';
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: Material(
                                    color: Colors.white.withOpacity(0.07),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                      side: BorderSide(
                                        color: Colors.white.withOpacity(0.14),
                                      ),
                                    ),
                                    child: ListTile(
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      leading: CircleAvatar(
                                        radius: 21,
                                        backgroundColor: const Color(0xFF0F172A),
                                        backgroundImage: _getAvatarProvider(
                                          f['avatar'],
                                          uname,
                                        ),
                                      ),
                                      title: Text(
                                        uname,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14.5,
                                        ),
                                      ),
                                      subtitle: const Text(
                                        'Bạn bè • Nhấn để nhắn tin',
                                        style: TextStyle(
                                          color: Color(0xFF34D399),
                                          fontSize: 12,
                                        ),
                                      ),
                                      trailing: const Icon(
                                        Icons.send_rounded,
                                        color: Color(0xFF38BDF8),
                                        size: 18,
                                      ),
                                      onTap: () {
                                        Navigator.pop(ctx);
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) => ChatScreen(
                                              partnerId: f['id'],
                                              partnerName: uname,
                                              partnerAvatar: f['avatar'],
                                            ),
                                          ),
                                        ).then((_) => _loadConversations());
                                      },
                                    ),
                                  ),
                                );
                              },
                            ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

@override
  Widget build(BuildContext context) {
    final bool canPop = Navigator.canPop(context);
    final items = _filteredConversations;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: LayoutBuilder(
        builder: (context, constraints) {
          // Tránh lỗi RenderFlex khi viewport bị thu nhỏ tạm thời (< 120px)
          if (constraints.maxHeight < 120 || constraints.maxWidth < 120) {
            return const SizedBox.shrink();
          }

          return Stack(
            children: [
              if (!widget.isEmbedded)
                Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xFF0F172A),
                        Color(0xFF1E1B4B),
                        Color(0xFF312E81),
                      ],
                    ),
                  ),
                ),
              SafeArea(
                bottom: false,
                child: RefreshIndicator(
                  color: const Color(0xFF38BDF8),
                  backgroundColor: const Color(0xFF1E1B4B),
                  onRefresh: () => _loadConversations(),
                  child: CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      // Header, thanh tìm kiếm và bộ lọc
                      SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                              child: Row(
                                children: [
                                  if (canPop) ...[
                                    IconButton(
                                      onPressed: () => Navigator.pop(context),
                                      icon: Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withOpacity(0.12),
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color:
                                                Colors.white.withOpacity(0.22),
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.arrow_back_ios_new_rounded,
                                          size: 17,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                  ],
                                  const Expanded(
                                    child: GradientGlassText(
                                      'Tin nhắn & Trò chuyện',
                                      colors: [
                                        Colors.white,
                                        Color(0xFFBAE6FD),
                                        Color(0xFF38BDF8),
                                      ],
                                      style: TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.3,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Soạn tin nhắn mới',
                                    onPressed: _openNewChatSheet,
                                    icon: Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        gradient: const LinearGradient(
                                          colors: [
                                            Color(0xFF0284C7),
                                            Color(0xFF6366F1),
                                          ],
                                        ),
                                        shape: BoxShape.circle,
                                        boxShadow: [
                                          BoxShadow(
                                            color: const Color(0xFF38BDF8)
                                                .withOpacity(0.35),
                                            blurRadius: 10,
                                          ),
                                        ],
                                      ),
                                      child: const Icon(
                                        Icons.edit_square,
                                        size: 18,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(18),
                                child: BackdropFilter(
                                  filter:
                                      ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                                  child: TextField(
                                    controller: _searchCtrl,
                                    onChanged: (_) => setState(() {}),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 14.5,
                                    ),
                                    decoration: InputDecoration(
                                      hintText: 'Tìm kiếm cuộc trò chuyện...',
                                      hintStyle: TextStyle(
                                        color: Colors.white.withOpacity(0.45),
                                      ),
                                      prefixIcon: const Icon(
                                        Icons.search_rounded,
                                        color: Color(0xFF38BDF8),
                                        size: 20,
                                      ),
                                      suffixIcon: _searchCtrl.text.isNotEmpty
                                          ? IconButton(
                                              icon: const Icon(
                                                Icons.close_rounded,
                                                color: Colors.white70,
                                                size: 18,
                                              ),
                                              onPressed: () {
                                                _searchCtrl.clear();
                                                setState(() {});
                                              },
                                            )
                                          : null,
                                      filled: true,
                                      fillColor: Colors.white.withOpacity(0.08),
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                        vertical: 12,
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(18),
                                        borderSide: BorderSide(
                                          color: Colors.white.withOpacity(0.18),
                                        ),
                                      ),
                                      focusedBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(18),
                                        borderSide: const BorderSide(
                                          color: Color(0xFF38BDF8),
                                          width: 1.5,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Padding(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 0, 16, 10),
                              child: SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: [
                                    _buildFilterChip('all', 'Tất cả'),
                                    const SizedBox(width: 8),
                                    _buildFilterChip('unread', 'Chưa đọc'),
                                    const SizedBox(width: 8),
                                    _buildFilterChip('friends', 'Bạn bè'),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Nội dung danh sách hội thoại
                      if (_isLoading)
                        const SliverFillRemaining(
                          hasScrollBody: false,
                          child: Center(
                            child: CircularProgressIndicator(
                              color: Color(0xFF38BDF8),
                            ),
                          ),
                        )
                      else if (items.isEmpty)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(24, 32, 24, 110),
                            child: Container(
                              padding: const EdgeInsets.all(28),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.07),
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(
                                  color: Colors.white.withOpacity(0.16),
                                ),
                              ),
                              child: Column(
                                children: [
                                  Icon(
                                    Icons.forum_outlined,
                                    size: 54,
                                    color: const Color(0xFF38BDF8)
                                        .withOpacity(0.65),
                                  ),
                                  const SizedBox(height: 14),
                                  const Text(
                                    'Chưa có cuộc trò chuyện nào',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Bắt đầu kết nối và nhắn tin trực tiếp với bạn bè trong cộng đồng nhật ký.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: Colors.white.withOpacity(0.68),
                                      fontSize: 13.5,
                                      height: 1.4,
                                    ),
                                  ),
                                  const SizedBox(height: 18),
                                  ElevatedButton.icon(
                                    onPressed: _openNewChatSheet,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF38BDF8),
                                      foregroundColor: const Color(0xFF0F172A),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 18,
                                        vertical: 11,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                    icon: const Icon(
                                      Icons.send_rounded,
                                      size: 17,
                                    ),
                                    label: const Text(
                                      'Bắt đầu trò chuyện',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        )
                      else
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 2, 16, 110),
                          sliver: SliverList(
                            delegate: SliverChildBuilderDelegate(
                              (context, idx) =>
                                  _buildConversationTile(items[idx]),
                              childCount: items.length,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildFilterChip(String key, String label) {
    final bool selected = _activeFilter == key;
    return GestureDetector(
      onTap: () => setState(() => _activeFilter = key),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected
              ? const Color(0xFF38BDF8)
              : Colors.white.withOpacity(0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected
                ? const Color(0xFF38BDF8)
                : Colors.white.withOpacity(0.18),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? const Color(0xFF0F172A) : Colors.white70,
            fontWeight: selected ? FontWeight.bold : FontWeight.w500,
            fontSize: 12.5,
          ),
        ),
      ),
    );
  }

  Widget _buildConversationTile(Map<String, dynamic> conv) {
    final partner = conv['partner'] ?? {};
    final int partnerId = partner['id'];
    final String username = partner['username'] ?? 'Thành viên';
    final bool isFriend = partner['is_friend'] == true;
    final String lastMsg = conv['last_message'] ?? '';
    final String lastTime = conv['last_time'] ?? '';
    final bool isLastMine = conv['is_last_mine'] == true;
    final int unreadCount = (conv['unread_count'] ?? 0) as int;
    final bool hasUnread = unreadCount > 0;

    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Material(
            color: hasUnread
                ? const Color(0xFF38BDF8).withOpacity(0.13)
                : Colors.white.withOpacity(0.08),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(
                color: hasUnread
                    ? const Color(0xFF38BDF8).withOpacity(0.55)
                    : Colors.white.withOpacity(0.18),
                width: hasUnread ? 1.3 : 1.0,
              ),
            ),
            child: InkWell(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ChatScreen(
                      partnerId: partnerId,
                      partnerName: username,
                      partnerAvatar: partner['avatar'],
                    ),
                  ),
                ).then((_) => _loadConversations(silent: true));
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => PublicProfileScreen(
                              userId: partnerId,
                              initialUsername: username,
                              initialAvatar: partner['avatar'],
                            ),
                          ),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: isFriend
                                ? const [Color(0xFF34D399), Color(0xFF38BDF8)]
                                : [
                                    Colors.white.withOpacity(0.35),
                                    Colors.white.withOpacity(0.15),
                                  ],
                          ),
                        ),
                        child: CircleAvatar(
                          radius: 25,
                          backgroundColor: const Color(0xFF0F172A),
                          backgroundImage: _getAvatarProvider(
                            partner['avatar'],
                            username,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  username,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 15.5,
                                    fontWeight: hasUnread
                                        ? FontWeight.w800
                                        : FontWeight.bold,
                                  ),
                                ),
                              ),
                              if (isFriend) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF34D399)
                                        .withOpacity(0.16),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Text(
                                    'Bạn bè',
                                    style: TextStyle(
                                      color: Color(0xFF34D399),
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                              const Spacer(),
                              Text(
                                lastTime,
                                style: TextStyle(
                                  color: hasUnread
                                      ? const Color(0xFF38BDF8)
                                      : Colors.white.withOpacity(0.5),
                                  fontSize: 11.5,
                                  fontWeight: hasUnread
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  isLastMine ? 'Bạn: $lastMsg' : lastMsg,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: hasUnread
                                        ? Colors.white
                                        : Colors.white.withOpacity(0.65),
                                    fontSize: 13.5,
                                    fontWeight: hasUnread
                                        ? FontWeight.w600
                                        : FontWeight.normal,
                                  ),
                                ),
                              ),
                              if (hasUnread) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF34D399),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    unreadCount > 99 ? '99+' : '$unreadCount',
                                    style: const TextStyle(
                                      color: Color(0xFF0F172A),
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}