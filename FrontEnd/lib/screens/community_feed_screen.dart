import 'dart:async';
import 'dart:convert';
import 'dart:ui';

import 'package:flutter/material.dart';

import '../services/api_service.dart';
import 'conversations_screen.dart';
import 'journal_detail_screen.dart';
import 'notifications_screen.dart';
import 'public_profile_screen.dart';
import '../widgets/journal_comments_sheet.dart';


class CommunityFeedScreen extends StatefulWidget {
  const CommunityFeedScreen({super.key});

  @override
  State<CommunityFeedScreen> createState() => _CommunityFeedScreenState();
}

class _CommunityFeedScreenState extends State<CommunityFeedScreen> {
  final _apiService = ApiService();
  final _scrollController = ScrollController();
  final _searchController = TextEditingController();
  Timer? _debounce;
  Timer? _notifTimer;

  List _feedItems = [];
  List _mutualFriends = [];
  List _matchedUsers = [];
  int _unreadNotifCount = 0;
  int _unreadMsgCount = 0;

  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  int _currentPage = 1;
  String? _errorMessage;

  // Trạng thái bộ lọc
  String _selectedFeedFilter = 'all'; // 'all', 'following', hoặc 'friends'
  String _selectedMood = 'Tất cả';
  final List _moodOptions = [
    'Tất cả',
    'Tích cực',
    'Năng suất',
    'Bình yên',
    'Biết ơn',
    'Suy tư',
  ];

  @override
  void initState() {
    super.initState();
    _loadFeed(refresh: true);
    _loadUnreadNotifCount();
    _scrollController.addListener(_onScroll);

    // Tự động kiểm tra thông báo và tin nhắn chưa đọc mỗi 15 giây
    _notifTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      _loadUnreadNotifCount();
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _notifTimer?.cancel();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
            _scrollController.position.maxScrollExtent - 200 &&
        !_isLoadingMore &&
        _hasMore) {
      _loadMore();
    }
  }

  void _onSearchChanged(String value) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), () {
      _loadFeed(refresh: true);
    });
  }

  _loadUnreadNotifCount() async {
    final res = await _apiService.getNotifications();
    final msgRes = await _apiService.getConversations();
    if (!mounted) return;
    setState(() {
      if (res is Map && res['success'] == true) {
        _unreadNotifCount = res['unread_count'] ?? 0;
      }
      if (msgRes is Map && msgRes['success'] == true) {
        _unreadMsgCount = msgRes['total_unread'] ?? 0;
      }
    });
  }

  _loadFeed({bool refresh = false}) async {
    if (refresh) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
        _currentPage = 1;
        _hasMore = true;
        if (_searchController.text.trim().isEmpty) {
          _matchedUsers = [];
        }
      });
      _loadUnreadNotifCount();
    }

    if (_selectedFeedFilter == 'friends') {
      final friendsList = await _apiService.getMutualFriends();
      if (mounted) {
        setState(() {
          _mutualFriends = friendsList is List ? friendsList : [];
        });
      }
    }

    final res = await _apiService.getPublicFeed(
      page: 1,
      limit: 15,
      filter: _selectedFeedFilter,
      mood: _selectedMood,
      query: _searchController.text,
    );
    if (!mounted) return;

    if (res is Map && res['success'] == true) {
      final List rawList = res['data'] ?? [];
      final List rawUsers = res['users'] ?? [];
      setState(() {
        _feedItems = rawList.map((e) => Map<String, dynamic>.from(e)).toList();
        _matchedUsers =
            rawUsers.map((e) => Map<String, dynamic>.from(e)).toList();
        _hasMore = rawList.length >= 15;
        _isLoading = false;
      });
    } else {
      setState(() {
        _errorMessage =
            (res is Map ? res['message'] : null) ?? 'Không thể tải bảng tin';
        _isLoading = false;
      });
    }
  }

  _loadMore() async {
    setState(() => _isLoadingMore = true);
    final nextPage = _currentPage + 1;

    final res = await _apiService.getPublicFeed(
      page: nextPage,
      limit: 15,
      filter: _selectedFeedFilter,
      mood: _selectedMood,
      query: _searchController.text,
    );
    if (!mounted) return;

    if (res is Map && res['success'] == true) {
      final List rawList = res['data'] ?? [];
      setState(() {
        _currentPage = nextPage;
        _feedItems.addAll(
          rawList.map((e) => Map<String, dynamic>.from(e)).toList(),
        );
        _hasMore = rawList.length >= 15;
        _isLoadingMore = false;
      });
    } else {
      setState(() => _isLoadingMore = false);
    }
  }

  void _openAuthorProfile(dynamic author) {
    final int? authorId = author['id'];
    if (authorId == null) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PublicProfileScreen(
          userId: authorId,
          initialUsername: author['username'] ?? 'Thành viên',
          initialAvatar: author['avatar'],
        ),
      ),
    ).then((_) {
      if (_selectedFeedFilter == 'following' ||
          _selectedFeedFilter == 'friends' ||
          _searchController.text.trim().isNotEmpty) {
        _loadFeed(refresh: true);
      }
    });
  }

  _openJournalDetail(Map<String, dynamic> item) async {
    final changed = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => JournalDetailScreen(initialJournal: item),
      ),
    );
    if (changed == true && mounted) {
      _loadFeed(refresh: true);
    }
  }

  _handleToggleLike(int index) async {
    final item = _feedItems[index];
    final int journalId = item['id'];
    final bool prevLiked = item['is_liked'] == true;
    final int prevCount = (item['likes_count'] ?? 0) as int;

    setState(() {
      item['is_liked'] = !prevLiked;
      item['likes_count'] = prevLiked
          ? (prevCount > 0 ? prevCount - 1 : 0)
          : prevCount + 1;
    });

    final res = await _apiService.toggleJournalReaction(journalId);
    if (!mounted) return;

    if (res is Map && res['success'] == true) {
      setState(() {
        item['is_liked'] = res['is_liked'] == true;
        item['likes_count'] = res['likes_count'] ?? item['likes_count'];
      });
    } else {
      setState(() {
        item['is_liked'] = prevLiked;
        item['likes_count'] = prevCount;
      });
    }
  }

void _openCommentsSheet(int index) {
    final item = _feedItems[index];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => JournalCommentsSheet(
        journalId: item['id'],
        journalTitle: item['title'] ?? '',
        onCommentsChanged: () {
          if (mounted) {
            _loadFeed(refresh: true);
          }
        },
      ),
    );
  }

  ImageProvider _getAvatarImageProvider(dynamic avatarData, String username) {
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
      'https://ui-avatars.com/api/?name=${Uri.encodeComponent(username)}&background=0284C7&color=fff&size=128',
    );
  }

  Widget _buildFilterHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(
        children: [
          // 1. Thanh tìm kiếm + Nút Tin nhắn + Nút Thông báo
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 42,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.09),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.white.withOpacity(0.18)),
                  ),
                  child: TextField(
                    controller: _searchController,
                    onChanged: _onSearchChanged,
                    style: const TextStyle(color: Colors.white, fontSize: 13.5),
                    decoration: InputDecoration(
                      hintText: 'Tìm nhật ký, thành viên...',
                      hintStyle: TextStyle(
                        color: Colors.white.withOpacity(0.45),
                        fontSize: 13.5,
                      ),
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        color: Colors.white.withOpacity(0.6),
                        size: 20,
                      ),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.close_rounded,
                                  size: 18, color: Colors.white60),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _matchedUsers = []);
                                _loadFeed(refresh: true);
                              },
                            )
                          : null,
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // Nút mở hộp thư Tin nhắn
              GestureDetector(
                onTap: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const ConversationsScreen(),
                    ),
                  );
                  _loadUnreadNotifCount();
                },
                child: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.09),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.white.withOpacity(0.18)),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      const Icon(
                        Icons.chat_bubble_rounded,
                        color: Color(0xFF38BDF8),
                        size: 20,
                      ),
                      if (_unreadMsgCount > 0)
                        Positioned(
                          right: 6,
                          top: 6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 4.5, vertical: 1),
                            decoration: BoxDecoration(
                              color: const Color(0xFF34D399),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              _unreadMsgCount > 9 ? '9+' : '$_unreadMsgCount',
                              style: const TextStyle(
                                color: Color(0xFF0F172A),
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // Nút mở màn hình Thông báo
              GestureDetector(
                onTap: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const NotificationsScreen(),
                    ),
                  );
                  _loadUnreadNotifCount();
                },
                child: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.09),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.white.withOpacity(0.18)),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      const Icon(
                        Icons.notifications_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
                      if (_unreadNotifCount > 0)
                        Positioned(
                          right: 6,
                          top: 6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 4.5, vertical: 1),
                            decoration: BoxDecoration(
                              color: Colors.pinkAccent,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              _unreadNotifCount > 9
                                  ? '9+'
                                  : '$_unreadNotifCount',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // 2. Thanh chuyển danh mục: Tất cả | Theo dõi | Bạn bè
          Container(
            height: 40,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.09),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withOpacity(0.18)),
            ),
            child: Row(
              children: [
                Expanded(child: _buildScopeTab('Tất cả', 'all')),
                Expanded(child: _buildScopeTab('Theo dõi', 'following')),
                Expanded(child: _buildScopeTab('Bạn bè', 'friends')),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // 3. Kết quả tìm kiếm Hồ sơ thành viên (hiện khi có từ khóa và tìm thấy người dùng)
          if (_searchController.text.trim().isNotEmpty &&
              _matchedUsers.isNotEmpty) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Hồ sơ thành viên (${_matchedUsers.length})',
                style: const TextStyle(
                  color: Color(0xFF38BDF8),
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 68,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: _matchedUsers.length,
                itemBuilder: (context, idx) {
                  final u = _matchedUsers[idx];
                  final uname = u['username'] ?? 'Thành viên';
                  final bool isFriend = u['is_friend'] == true;
                  final bool isFollowing = u['is_following'] == true;

                  return GestureDetector(
                    onTap: () => _openAuthorProfile(u),
                    child: Container(
                      width: 155,
                      margin: const EdgeInsets.only(right: 10),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isFriend
                              ? const Color(0xFFFBBF24).withOpacity(0.5)
                              : Colors.white.withOpacity(0.16),
                        ),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 19,
                            backgroundColor: const Color(0xFF0F172A),
                            backgroundImage: _getAvatarImageProvider(
                              u['avatar'],
                              uname,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  uname,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  u['is_me'] == true
                                      ? 'Bạn'
                                      : isFriend
                                          ? 'Bạn bè'
                                          : isFollowing
                                              ? 'Đang theo dõi'
                                              : '${u['followers_count'] ?? 0} theo dõi',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: isFriend
                                        ? const Color(0xFFFBBF24)
                                        : isFollowing
                                            ? const Color(0xFF34D399)
                                            : Colors.white60,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
          ],

          // 4. Dải danh sách bạn bè (chỉ hiện khi đang chọn tab Bạn bè và có bạn bè)
          if (_selectedFeedFilter == 'friends' &&
              _mutualFriends.isNotEmpty) ...[
            SizedBox(
              height: 76,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: _mutualFriends.length,
                itemBuilder: (context, idx) {
                  final friend = _mutualFriends[idx];
                  final fname = friend['username'] ?? 'Bạn bè';
                  return GestureDetector(
                    onTap: () => _openAuthorProfile(friend),
                    child: Container(
                      width: 64,
                      margin: const EdgeInsets.only(right: 10),
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(2),
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [Color(0xFF34D399), Color(0xFF38BDF8)],
                              ),
                            ),
                            child: CircleAvatar(
                              radius: 22,
                              backgroundColor: const Color(0xFF0F172A),
                              backgroundImage: _getAvatarImageProvider(
                                friend['avatar'],
                                fname,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            fname,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
          ],

          // 5. Dải chip lọc theo tâm trạng
          SizedBox(
            height: 32,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: _moodOptions.length,
              itemBuilder: (context, idx) {
                final mood = _moodOptions[idx];
                final isSelected = _selectedMood == mood;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(mood),
                    selected: isSelected,
                    onSelected: (_) {
                      setState(() => _selectedMood = mood);
                      _loadFeed(refresh: true);
                    },
                    selectedColor: const Color(0xFF34D399).withOpacity(0.28),
                    backgroundColor: Colors.white.withOpacity(0.07),
                    labelStyle: TextStyle(
                      color: isSelected
                          ? const Color(0xFF34D399)
                          : Colors.white70,
                      fontSize: 12,
                      fontWeight:
                          isSelected ? FontWeight.bold : FontWeight.normal,
                    ),
                    side: BorderSide(
                      color: isSelected
                          ? const Color(0xFF34D399)
                          : Colors.white.withOpacity(0.15),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    visualDensity: VisualDensity.compact,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScopeTab(String label, String value) {
    final bool isActive = _selectedFeedFilter == value;
    return GestureDetector(
      onTap: () {
        if (_selectedFeedFilter != value) {
          setState(() => _selectedFeedFilter = value);
          _loadFeed(refresh: true);
        }
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isActive ? const Color(0xFF38BDF8) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isActive ? const Color(0xFF0F172A) : Colors.white70,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  Widget _buildVisibilityBadge(String? visibility) {
    IconData icon;
    String label;
    Color color;

    switch (visibility) {
      case 'followers':
        icon = Icons.person_add_alt_1_rounded;
        label = 'Người theo dõi';
        color = const Color(0xFF38BDF8);
        break;
      case 'friends':
        icon = Icons.people_alt_rounded;
        label = 'Bạn bè';
        color = const Color(0xFFFBBF24);
        break;
      case 'private':
        icon = Icons.lock_outline_rounded;
        label = 'Riêng tư';
        color = Colors.white70;
        break;
      case 'public':
      default:
        icon = Icons.public_rounded;
        label = 'Công khai';
        color = const Color(0xFF34D399);
        break;
    }

    return Flexible(
      flex: 0,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: color.withOpacity(0.16),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        children: [
          _buildFilterHeader(),
          Expanded(
            child: RefreshIndicator(
              color: const Color(0xFF34D399),
              backgroundColor: const Color(0xFF1E1B4B),
              onRefresh: () async => await _loadFeed(refresh: true),
              child: _isLoading
                  ? const Center(
                      child:
                          CircularProgressIndicator(color: Color(0xFF34D399)),
                    )
                  : _errorMessage != null
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(24),
                          children: [
                            const SizedBox(height: 60),
                            Icon(Icons.cloud_off_rounded,
                                size: 56, color: Colors.white.withOpacity(0.4)),
                            const SizedBox(height: 12),
                            Text(
                              _errorMessage!,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  color: Colors.white.withOpacity(0.8),
                                  fontSize: 15),
                            ),
                            const SizedBox(height: 16),
                            Center(
                              child: ElevatedButton.icon(
                                onPressed: () => _loadFeed(refresh: true),
                                icon: const Icon(Icons.refresh_rounded),
                                label: const Text('Thử lại'),
                              ),
                            ),
                          ],
                        )
                      : _feedItems.isEmpty
                          ? ListView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.all(24),
                              children: [
                                SizedBox(
                                    height: _matchedUsers.isNotEmpty ? 32 : 70),
                                Icon(
                                  _matchedUsers.isNotEmpty
                                      ? Icons.article_outlined
                                      : Icons.explore_off_rounded,
                                  size: 54,
                                  color: Colors.white.withOpacity(0.35),
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  _matchedUsers.isNotEmpty
                                      ? 'Chưa có bài nhật ký hiển thị'
                                      : _selectedFeedFilter == 'friends'
                                          ? 'Chưa có bài viết từ bạn bè'
                                          : _selectedFeedFilter == 'following'
                                              ? 'Chưa có bài viết từ người bạn theo dõi'
                                              : 'Không tìm thấy kết quả phù hợp',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white.withOpacity(0.85),
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  _matchedUsers.isNotEmpty
                                      ? 'Bấm vào thẻ hồ sơ thành viên phía trên để xem trang cá nhân hoặc theo dõi họ.'
                                      : _selectedFeedFilter == 'friends'
                                          ? 'Khi bạn và một thành viên cùng theo dõi lẫn nhau, hai bạn sẽ trở thành bạn bè và thấy nhật ký của nhau tại đây.'
                                          : _selectedFeedFilter == 'following'
                                              ? 'Hãy bấm vào tên tác giả trên bảng tin "Tất cả" để theo dõi họ nhé!'
                                              : 'Thử thay đổi từ khóa tìm kiếm hoặc chọn tâm trạng khác.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white.withOpacity(0.6),
                                    fontSize: 13.5,
                                  ),
                                ),
                              ],
                            )
                          : ListView.builder(
                              controller: _scrollController,
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding:
                                  const EdgeInsets.fromLTRB(16, 6, 16, 110),
                              itemCount:
                                  _feedItems.length + (_isLoadingMore ? 1 : 0),
                              itemBuilder: (context, index) {
                                if (index == _feedItems.length) {
                                  return const Padding(
                                    padding: EdgeInsets.symmetric(vertical: 16),
                                    child: Center(
                                      child: CircularProgressIndicator(
                                        color: Color(0xFF34D399),
                                      ),
                                    ),
                                  );
                                }
                                return _buildFeedCard(index);
                              },
                            ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeedCard(int index) {
    final item = _feedItems[index];
    final author = item['author'] ?? {};
    final authorName = author['username'] ?? 'Thành viên';
    final List images = item['images'] ?? [];
    final List audios = item['audios'] ?? [];
    final List todos = item['todos'] ?? [];
    final bool isLiked = item['is_liked'] == true;
    final int likesCount = (item['likes_count'] ?? 0) as int;
    final int commentsCount = (item['comments_count'] ?? 0) as int;

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _openJournalDetail(item),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.09),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Colors.white.withOpacity(0.2)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header Tác giả (Bấm để mở Trang cá nhân)
                  GestureDetector(
                    onTap: () => _openAuthorProfile(author),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(2),
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              colors: [Color(0xFF34D399), Color(0xFF38BDF8)],
                            ),
                          ),
                          child: CircleAvatar(
                            radius: 20,
                            backgroundColor: const Color(0xFF0F172A),
                            backgroundImage: _getAvatarImageProvider(
                              author['avatar'],
                              authorName,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      authorName,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    size: 16,
                                    color: Colors.white.withOpacity(0.5),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${item['entry_date'] ?? ''} • ${item['mood'] ?? 'Tích cực'}',
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.65),
                                  fontSize: 12,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        _buildVisibilityBadge(item['visibility']?.toString()),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Tiêu đề & Nội dung
                  Text(
                    item['title'] ?? '',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if ((item['content'] ?? '').toString().isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      item['content'],
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.85),
                        fontSize: 14,
                        height: 1.45,
                      ),
                    ),
                  ],

                  // Hình ảnh đính kèm
                  if (images.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 140,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        itemCount: images.length,
                        itemBuilder: (context, imgIdx) {
                          final raw = images[imgIdx].toString();
                          return Container(
                            width: 140,
                            height: 140,
                            margin: const EdgeInsets.only(right: 10),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                  color: Colors.white.withOpacity(0.2)),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: raw.startsWith('/uploads/') ||
                                    raw.startsWith('http')
                                ? Image.network(
                                    ApiService.resolveImageUrl(raw),
                                    fit: BoxFit.cover,
                                  )
                                : Image.memory(
                                    base64Decode(raw.contains(',')
                                        ? raw.split(',').last
                                        : raw),
                                    fit: BoxFit.cover,
                                  ),
                          );
                        },
                      ),
                    ),
                  ],

                  // Huy hiệu ghi âm
                  if (audios.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFBBF24).withOpacity(0.14),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: const Color(0xFFFBBF24).withOpacity(0.35)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.graphic_eq_rounded,
                              size: 16, color: Color(0xFFFBBF24)),
                          const SizedBox(width: 6),
                          Text(
                            'Đính kèm ${audios.length} bản ghi âm',
                            style: const TextStyle(
                              color: Color(0xFFFBBF24),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  // Danh sách việc cần làm
                  if (todos.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.22),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Mục tiêu trong ngày (${todos.where((t) => t['is_done'] == true).length}/${todos.length})',
                            style: const TextStyle(
                              color: Color(0xFF38BDF8),
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          ...todos.take(3).map((t) {
                            final isDone = t['is_done'] == true;
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2),
                              child: Row(
                                children: [
                                  Icon(
                                    isDone
                                        ? Icons.check_circle_rounded
                                        : Icons.radio_button_unchecked_rounded,
                                    size: 15,
                                    color: isDone
                                        ? const Color(0xFF34D399)
                                        : Colors.white54,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      t['text'] ?? '',
                                      style: TextStyle(
                                        color: isDone
                                            ? Colors.white38
                                            : Colors.white.withOpacity(0.85),
                                        fontSize: 12.5,
                                        decoration: isDone
                                            ? TextDecoration.lineThrough
                                            : null,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 12),
                  Divider(color: Colors.white.withOpacity(0.14), height: 1),
                  const SizedBox(height: 8),

                  // Thanh tương tác Thả tim & Bình luận (dùng Wrap để chống tràn chiều ngang)
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      InkWell(
                        onTap: () => _handleToggleLike(index),
                        borderRadius: BorderRadius.circular(14),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: isLiked
                                ? Colors.pinkAccent.withOpacity(0.22)
                                : Colors.white.withOpacity(0.07),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isLiked
                                  ? Colors.pinkAccent
                                  : Colors.white.withOpacity(0.15),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isLiked
                                    ? Icons.favorite_rounded
                                    : Icons.favorite_border_rounded,
                                size: 18,
                                color: isLiked
                                    ? Colors.pinkAccent
                                    : Colors.white70,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '$likesCount Thích',
                                style: TextStyle(
                                  color: isLiked
                                      ? Colors.pinkAccent.shade100
                                      : Colors.white70,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () => _openCommentsSheet(index),
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.07),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: Colors.white.withOpacity(0.15),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.chat_bubble_outline_rounded,
                                size: 17,
                                color: Color(0xFF38BDF8),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '$commentsCount Bình luận',
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}