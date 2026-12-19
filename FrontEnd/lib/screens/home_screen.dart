import 'dart:async';
import 'dart:ui';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../widgets/glass_text.dart';
import '../widgets/avatar_crop_dialog.dart';
import '../widgets/journal_speed_dial_fab.dart';
import '../services/api_service.dart';
import 'login_screen.dart';
import 'note_editor_screen.dart';
import 'journal_editor_screen.dart';
import 'calendar_screen.dart';
import 'community_feed_screen.dart';
import 'conversations_screen.dart';
import 'public_profile_screen.dart';
import 'journal_detail_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _apiService = ApiService();
  final _searchController = TextEditingController();
  Timer? _debounce;

  // 0: Cộng đồng, 1: Nhật ký, 2: Ghi chú, 3: Lịch, 4: Hồ sơ
int _currentTab = 0;
  int _journalSubTab = 0;
  int _unreadMsgCount = 0;
  Timer? _msgPollTimer;
  Map<String, dynamic>? _userProfile;
  List<dynamic> _journals = [];
  List<dynamic> _notes = [];
  bool _isLoading = true;
  bool _isSearching = false;

  @override
  void initState() {
    super.initState();
    _loadData();
    _loadUnreadMsgCount();
    _msgPollTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      _loadUnreadMsgCount();
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _msgPollTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadUnreadMsgCount() async {
    final res = await _apiService.getConversations();
    if (!mounted) return;
    if (res is Map && res['success'] == true) {
      setState(() {
        _unreadMsgCount = res['total_unread'] ?? 0;
      });
    }
  }

  _loadData() async {
    setState(() => _isLoading = true);

    final profileRes = await _apiService.getProfile();
    if (profileRes['success'] == true) {
      _userProfile = profileRes['data'];
      final role = _userProfile?['role']?.toString().toLowerCase();
      final keyword = _searchController.text.trim();

      final journalsData = await _apiService.getJournals();
      _journals = journalsData is List ? journalsData : [];

      if (keyword.isNotEmpty) {
        _notes = await _apiService.searchNotes(keyword);
      } else if (role == 'admin') {
        _notes = await _apiService.getAllNotesAdmin();
      } else {
        _notes = await _apiService.getMyNotes();
      }
    }

    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  void _onSearchChanged(String query) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () async {
      setState(() => _isSearching = true);
      final trimmed = query.trim();

      if (trimmed.isEmpty) {
        final role = _userProfile?['role']?.toString().toLowerCase();
        _notes = role == 'admin'
            ? await _apiService.getAllNotesAdmin()
            : await _apiService.getMyNotes();
      } else {
        _notes = await _apiService.searchNotes(trimmed);
      }

      if (mounted) {
        setState(() => _isSearching = false);
      }
    });
  }

  void _handleLogout() async {
    await _apiService.logout();
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => const LoginScreen()),
    );
  }

  void _openJournalEditor([Map<String, dynamic>? journal]) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => JournalEditorScreen(journal: journal),
      ),
    );
    if (result == true) {
      _loadData();
    }
  }

  void _openNoteEditor([Map<String, dynamic>? note]) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => NoteEditorScreen(note: note)),
    );
    if (result == true) {
      _loadData();
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(
                isError ? Icons.error_outline : Icons.check_circle_outline,
                color: Colors.white,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          backgroundColor: isError
              ? Colors.redAccent.shade700
              : Colors.teal.shade600,
          behavior: SnackBarBehavior.fixed,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
          ),
        ),
      );
  }

  Future<void> _pickAndCropAvatar() async {
    try {
      final picker = ImagePicker();
      final XFile? pickedFile = await picker.pickImage(
        source: ImageSource.gallery,
      );
      if (pickedFile == null) return;

      final bytes = await pickedFile.readAsBytes();
      if (!mounted) return;

      final String? croppedBase64 = await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (context) => AvatarCropDialog(imageBytes: bytes),
      );

      if (croppedBase64 == null || croppedBase64.isEmpty) return;

      final res = await _apiService.updateAvatar(croppedBase64);
      if (!mounted) return;

      final isSuccess = res['success'] == true;
      _showSnackBar(
        res['message'] ?? 'Hoàn tất cập nhật ảnh đại diện',
        isError: !isSuccess,
      );

      if (isSuccess) {
        setState(() {
          if (_userProfile != null) {
            _userProfile!['avatar'] = res['avatar'] ?? croppedBase64;
          }
        });
        _loadData();
      }
    } catch (e) {
      _showSnackBar('Không thể chọn ảnh: $e', isError: true);
    }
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

  void _toggleTodoInline(Map<String, dynamic> journal, int todoIndex) async {
    final rawTodos = journal['todos'] ?? [];
    final updatedTodos = List<dynamic>.from(
      rawTodos.map((e) => Map<String, dynamic>.from(e)),
    );

    updatedTodos[todoIndex]['is_done'] =
        !(updatedTodos[todoIndex]['is_done'] == true);

    setState(() {
      journal['todos'] = updatedTodos;
    });

    await _apiService.updateJournal(
      journalId: journal['id'],
      entryDate: journal['entry_date'],
      title: journal['title'],
      content: journal['content'] ?? '',
      mood: journal['mood'] ?? 'Tích cực',
      images: List<String>.from(journal['images'] ?? []),
      audios: List<String>.from(journal['audios'] ?? []),
      todos: updatedTodos,
      visibility: journal['visibility'] ?? 'private',
    );
  }

  void _deleteJournal(int journalId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1E1B4B),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: Colors.white.withOpacity(0.2)),
        ),
        title: const Text(
          'Xóa nhật ký',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Bạn có chắc chắn muốn xóa trang nhật ký này không?',
          style: TextStyle(color: Colors.white.withOpacity(0.8)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(
              'Hủy',
              style: TextStyle(color: Colors.white.withOpacity(0.7)),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent.shade700,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Xóa', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      final res = await _apiService.deleteJournal(journalId);
      if (!mounted) return;
      _showSnackBar(
        res['message'] ?? 'Đã xóa nhật ký',
        isError: res['success'] != true,
      );
      if (res['success'] == true) {
        _loadData();
      }
    }
  }

  void _deleteNote(int noteId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1E1B4B),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: Colors.white.withOpacity(0.2)),
        ),
        title: const Text(
          'Xác nhận xóa',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Bạn có chắc chắn muốn xóa ghi chú này không?',
          style: TextStyle(color: Colors.white.withOpacity(0.8)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(
              'Hủy',
              style: TextStyle(color: Colors.white.withOpacity(0.7)),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent.shade700,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Xóa', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      final res = await _apiService.deleteNote(noteId);
      if (!mounted) return;
      final bool isSuccess = res['success'] == true;
      _showSnackBar(res['message'] ?? 'Xóa thành công', isError: !isSuccess);
      if (isSuccess) {
        _loadData();
      }
    }
  }

  String _parseHtmlString(String htmlString) {
    return htmlString
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll('&nbsp;', ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  String get _todayDateKey {
    final now = DateTime.now();
    final y = now.year.toString().padLeft(4, '0');
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  void _showChangePasswordBottomSheet() {
    final oldPassCtrl = TextEditingController();
    final newPassCtrl = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1E1B4B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) => Container(
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border(
            top: BorderSide(color: Colors.white.withOpacity(0.25), width: 1.5),
          ),
        ),
        padding: EdgeInsets.only(
          top: 20,
          left: 24,
          right: 24,
          bottom: MediaQuery.of(context).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            const Row(
              children: [
                Icon(
                  Icons.lock_reset_rounded,
                  color: Color(0xFF38BDF8),
                  size: 26,
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Đổi mật khẩu',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            _buildModalTextField(
              controller: oldPassCtrl,
              label: 'Mật khẩu hiện tại',
              icon: Icons.lock_outline_rounded,
              obscureText: true,
            ),
            const SizedBox(height: 14),
            _buildModalTextField(
              controller: newPassCtrl,
              label: 'Mật khẩu mới',
              icon: Icons.vpn_key_outlined,
              obscureText: true,
            ),
            const SizedBox(height: 24),
            _buildGradientActionButton(
              label: 'CẬP NHẬT MẬT KHẨU',
              colors: const [Color(0xFF0284C7), Color(0xFF6366F1)],
              onPressed: () async {
                final res = await _apiService.changePassword(
                  oldPassword: oldPassCtrl.text,
                  newPassword: newPassCtrl.text,
                );
                if (!mounted) return;
                Navigator.pop(context);
                _showSnackBar(
                  res['message'] ?? 'Thao tác hoàn tất',
                  isError: res['success'] != true,
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showCreateUserBottomSheet() {
    final usernameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final passwordCtrl = TextEditingController();
    String selectedRole = 'user';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1E1B4B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Container(
          decoration: BoxDecoration(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(
              top: BorderSide(
                color: Colors.white.withOpacity(0.25),
                width: 1.5,
              ),
            ),
          ),
          padding: EdgeInsets.only(
            top: 20,
            left: 24,
            right: 24,
            bottom: MediaQuery.of(context).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              const Row(
                children: [
                  Icon(
                    Icons.person_add_alt_1_rounded,
                    color: Color(0xFF34D399),
                    size: 26,
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Thêm tài khoản mới',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              _buildModalTextField(
                controller: usernameCtrl,
                label: 'Tên người dùng',
                icon: Icons.person_outline_rounded,
              ),
              const SizedBox(height: 12),
              _buildModalTextField(
                controller: emailCtrl,
                label: 'Email',
                icon: Icons.alternate_email_rounded,
              ),
              const SizedBox(height: 12),
              _buildModalTextField(
                controller: passwordCtrl,
                label: 'Mật khẩu',
                icon: Icons.lock_outline_rounded,
                obscureText: true,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: selectedRole,
                dropdownColor: const Color(0xFF1E1B4B),
                style: const TextStyle(color: Colors.white, fontSize: 15),
                decoration: InputDecoration(
                  labelText: 'Phân quyền',
                  labelStyle: TextStyle(color: Colors.white.withOpacity(0.8)),
                  prefixIcon: const Icon(
                    Icons.admin_panel_settings_outlined,
                    color: Color(0xFF38BDF8),
                  ),
                  filled: true,
                  fillColor: Colors.white.withOpacity(0.08),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(
                      color: Colors.white.withOpacity(0.2),
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(
                      color: Color(0xFF38BDF8),
                      width: 1.8,
                    ),
                  ),
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'user',
                    child: Text('User (Người dùng)'),
                  ),
                  DropdownMenuItem(
                    value: 'admin',
                    child: Text('Admin (Quản trị)'),
                  ),
                ],
                onChanged: (val) {
                  if (val != null) setModalState(() => selectedRole = val);
                },
              ),
              const SizedBox(height: 24),
              _buildGradientActionButton(
                label: 'TẠO TÀI KHOẢN',
                colors: const [Color(0xFF059669), Color(0xFF10B981)],
                onPressed: () async {
                  final res = await _apiService.createUser(
                    username: usernameCtrl.text.trim(),
                    email: emailCtrl.text.trim(),
                    password: passwordCtrl.text.trim(),
                    roleName: selectedRole,
                  );
                  if (!mounted) return;
                  Navigator.pop(context);
                  _showSnackBar(
                    res['message'] ?? 'Thao tác hoàn tất',
                    isError: res['success'] != true,
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _getAppBarTitle() {
    switch (_currentTab) {
      case 0:
        return 'Cộng đồng Nhật ký';
      case 1:
        return _journalSubTab == 0 ? 'Nhật ký & Hôm nay' : 'Kho Ghi chú';
      case 4:
        return 'Hồ sơ cá nhân';
      default:
        return '';
    }
  }

  List<Color> _getAppBarColors() {
    switch (_currentTab) {
      case 0:
        return const [Colors.white, Color(0xFFA7F3D0), Color(0xFF34D399)];
      case 1:
        return _journalSubTab == 0
            ? const [Colors.white, Color(0xFFFDE68A), Color(0xFF38BDF8)]
            : const [Colors.white, Color(0xFFBAE6FD), Color(0xFF38BDF8)];
      default:
        return const [Colors.white, Color(0xFFBAE6FD), Color(0xFF38BDF8)];
    }
  }

  @override
  Widget build(BuildContext context) {
    final username = _userProfile?['username'] ?? 'User';
    final email = _userProfile?['email'] ?? 'N/A';
    final role = _userProfile?['role'] ?? 'user';
    final isAdmin = role.toString().toLowerCase() == 'admin';
final bool hideAppBar = _currentTab == 2 || _currentTab == 3;

    return Scaffold(
      extendBody: true,
      extendBodyBehindAppBar: !hideAppBar,
      appBar: hideAppBar
          ? null
          : AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              title: GradientGlassText(
                _getAppBarTitle(),
                colors: _getAppBarColors(),
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.3,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              actions: [
                if (_currentTab != 0)
                  _buildGlassAppBarAction(
                    icon: Icons.refresh_rounded,
                    tooltip: 'Làm mới',
                    onPressed: _loadData,
                  ),
                const SizedBox(width: 12),
              ],
            ),
      floatingActionButton: _currentTab == 1
          ? (_journalSubTab == 0
                ? JournalSpeedDialFab(onJournalSaved: () => _loadData())
                : Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(30),
                      gradient: const LinearGradient(
                        colors: [Color(0xFF0284C7), Color(0xFF6366F1)],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF6366F1).withOpacity(0.45),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: FloatingActionButton.extended(
                      heroTag: 'note_create_fab',
                      onPressed: () => _openNoteEditor(),
                      backgroundColor: Colors.transparent,
                      elevation: 0,
                      icon: const Icon(
                        Icons.note_add_rounded,
                        color: Colors.white,
                      ),
                      label: const Text(
                        'Tạo ghi chú',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ))
          : null,
      bottomNavigationBar: _buildBottomGlassNavBar(),
      body: Stack(
        children: [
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
          Positioned(
            top: -60,
            right: -50,
            child: _buildGlowOrb(
              230,
              const Color(0xFF6366F1).withOpacity(0.38),
            ),
          ),
          Positioned(
            bottom: -80,
            left: -60,
            child: _buildGlowOrb(
              260,
              const Color(0xFF06B6D4).withOpacity(0.28),
            ),
          ),
          _isLoading && _currentTab != 0 && _currentTab != 2 && _currentTab != 3
              ? const Center(
                  child: CircularProgressIndicator(color: Color(0xFF38BDF8)),
                )
              : IndexedStack(
                    index: _currentTab,
                    children: [
                      const CommunityFeedScreen(),
                      _buildMergedJournalAndNotesTab(username, isAdmin),
                      const ConversationsScreen(isEmbedded: true),
                      const CalendarScreen(isEmbedded: true),
                      _buildProfileTab(username, email, role, isAdmin),
                    ],
                  ),
        ],
      ),
    );
  }

Widget _buildBottomGlassNavBar() {
    final items = [
      {'icon': Icons.public_rounded, 'label': 'Cộng đồng'},
      {'icon': Icons.auto_stories_rounded, 'label': 'Nhật ký'},
      {'icon': Icons.chat_bubble_rounded, 'label': 'Tin nhắn'},
      {'icon': Icons.calendar_month_rounded, 'label': 'Lịch'},
      {'icon': Icons.person_rounded, 'label': 'Hồ sơ'},
    ];

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Container(
              height: 68,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A).withOpacity(0.88),
                borderRadius: BorderRadius.circular(26),
                border: Border.all(
                  color: Colors.white.withOpacity(0.22),
                  width: 1.3,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.35),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: List.generate(items.length, (index) {
                  final isSelected = _currentTab == index;
                  final Color activeColor = index == 0
                      ? const Color(0xFF34D399)
                      : (index == 1
                            ? const Color(0xFFFBBF24)
                            : const Color(0xFF38BDF8));

                  return Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        setState(() => _currentTab = index);
                        _loadUnreadMsgCount();
                        if (index == 1 || index == 4) {
                          _loadData();
                        }
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? activeColor.withOpacity(0.18)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Icon(
                                  items[index]['icon'] as IconData,
                                  size: 20,
                                  color: isSelected
                                      ? activeColor
                                      : Colors.white.withOpacity(0.55),
                                ),
                                if (index == 2 && _unreadMsgCount > 0)
                                  Positioned(
                                    right: -8,
                                    top: -4,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                        vertical: 1,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF34D399),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        _unreadMsgCount > 9
                                            ? '9+'
                                            : '$_unreadMsgCount',
                                        style: const TextStyle(
                                          color: Color(0xFF0F172A),
                                          fontSize: 9,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              items[index]['label'] as String,
                              style: TextStyle(
                                fontSize: 10,
                                height: 1.15,
                                fontWeight: isSelected
                                    ? FontWeight.bold
                                    : FontWeight.w500,
                                color: isSelected
                                    ? activeColor
                                    : Colors.white.withOpacity(0.65),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMergedJournalAndNotesTab(String username, bool isAdmin) {
    return SafeArea(
      child: Column(
        children: [
          // Thanh chuyển đổi nhanh giữa Nhật ký và Ghi chú
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
            child: Container(
              height: 44,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.08),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withOpacity(0.18)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _journalSubTab = 0),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _journalSubTab == 0
                              ? const Color(0xFFFBBF24)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.auto_stories_rounded,
                              size: 16,
                              color: _journalSubTab == 0
                                  ? const Color(0xFF0F172A)
                                  : Colors.white70,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Nhật ký (${_journals.length})',
                              style: TextStyle(
                                color: _journalSubTab == 0
                                    ? const Color(0xFF0F172A)
                                    : Colors.white70,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _journalSubTab = 1),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _journalSubTab == 1
                              ? const Color(0xFF38BDF8)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.sticky_note_2_rounded,
                              size: 16,
                              color: _journalSubTab == 1
                                  ? const Color(0xFF0F172A)
                                  : Colors.white70,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Ghi chú (${_notes.length})',
                              style: TextStyle(
                                color: _journalSubTab == 1
                                    ? const Color(0xFF0F172A)
                                    : Colors.white70,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: _journalSubTab == 0
                ? _buildJournalPriorityHomeTab(username)
                : _buildNotesTab(isAdmin),
          ),
        ],
      ),
    );
  }

Widget _buildJournalPriorityHomeTab(String username) {
    final todayKey = _todayDateKey;
    final todayJournals = _journals
        .where((j) => j['entry_date'] == todayKey)
        .toList();
    final otherJournals = _journals
        .where((j) => j['entry_date'] != todayKey)
        .toList();

    int totalTodos = 0;
    int doneTodos = 0;
    for (final j in _journals) {
      final List<dynamic> tList = j['todos'] ?? [];
      totalTodos += tList.length;
      doneTodos += tList.where((t) => t['is_done'] == true).length;
    }

    return SafeArea(
      child: RefreshIndicator(
        color: const Color(0xFFFBBF24),
        backgroundColor: const Color(0xFF1E1B4B),
        onRefresh: () async {
          await _loadData();
          await _loadUnreadMsgCount();
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        GradientGlassText(
                          'Xin chào, $username',
                          colors: const [
                            Colors.white,
                            Color(0xFFFDE68A),
                            Color(0xFF38BDF8),
                          ],
                          style: const TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.2,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Hôm nay: $todayKey',
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.68),
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  GestureDetector(
                    onTap: () => setState(() => _currentTab = 4),
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [Color(0xFFFBBF24), Color(0xFF38BDF8)],
                        ),
                      ),
                      child: CircleAvatar(
                        radius: 22,
                        backgroundColor: const Color(0xFF0F172A),
                        backgroundImage: _getAvatarImageProvider(
                          _userProfile?['avatar'],
                          username,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              Row(
                children: [
                  Expanded(
                    child: _buildStatCard(
                      icon: Icons.auto_stories_rounded,
                      color: const Color(0xFFFBBF24),
                      value: '${_journals.length}',
                      label: 'Trang nhật ký',
                      onTap: () => _openJournalEditor(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildStatCard(
                      icon: Icons.task_alt_rounded,
                      color: const Color(0xFF34D399),
                      value: '$doneTodos/$totalTodos',
                      label: 'Việc hoàn thành',
                      onTap: () {},
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildStatCard(
                      icon: Icons.sticky_note_2_rounded,
                      color: const Color(0xFF38BDF8),
                      value: '${_notes.length}',
                      label: 'Ghi chú lưu trữ',
                      onTap: () => setState(() => _journalSubTab = 1),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Thẻ truy cập nhanh chức năng Tin nhắn trên Dashboard
              GestureDetector(
                onTap: () {
                  setState(() => _currentTab = 2);
                  _loadUnreadMsgCount();
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF38BDF8).withOpacity(0.12),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: const Color(0xFF38BDF8).withOpacity(0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(
                          color: const Color(0xFF38BDF8).withOpacity(0.2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.chat_bubble_rounded,
                          color: Color(0xFF38BDF8),
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Tin nhắn & Trò chuyện',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _unreadMsgCount > 0
                                  ? 'Bạn có $_unreadMsgCount tin nhắn mới chưa đọc'
                                  : 'Nhắn tin trực tiếp với bạn bè và cộng đồng',
                              style: TextStyle(
                                color: _unreadMsgCount > 0
                                    ? const Color(0xFF34D399)
                                    : Colors.white70,
                                fontSize: 12,
                                fontWeight: _unreadMsgCount > 0
                                    ? FontWeight.w600
                                    : FontWeight.normal,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_unreadMsgCount > 0) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF34D399),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            _unreadMsgCount > 99 ? '99+' : '$_unreadMsgCount',
                            style: const TextStyle(
                              color: Color(0xFF0F172A),
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: Color(0xFF38BDF8),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              GlassSectionHeader(
                title: 'Nhật ký hôm nay',
                icon: Icons.wb_sunny_rounded,
                accentColor: const Color(0xFFFBBF24),
                trailing: TextButton.icon(
                  onPressed: () => setState(() => _currentTab = 3),
                  icon: const Icon(
                    Icons.calendar_month_rounded,
                    size: 16,
                    color: Color(0xFF38BDF8),
                  ),
                  label: const Text(
                    'Xem lịch',
                    style: TextStyle(color: Color(0xFF38BDF8), fontSize: 13),
                  ),
                ),
              ),
              const SizedBox(height: 8),

              if (todayJournals.isEmpty)
                _buildTodayEmptyPromptCard()
              else
                ...todayJournals.map(
                  (j) => _buildJournalCard(j, isTodayHighlight: true),
                ),

              const SizedBox(height: 20),

              if (otherJournals.isNotEmpty) ...[
                const GlassSectionHeader(
                  title: 'Nhật ký những ngày trước',
                  icon: Icons.history_edu_rounded,
                  accentColor: Color(0xFFA78BFA),
                ),
                const SizedBox(height: 10),
                ...otherJournals.map((j) => _buildJournalCard(j)),
                const SizedBox(height: 12),
              ],

              GlassSectionHeader(
                title: 'Ghi chú nhanh',
                icon: Icons.sticky_note_2_outlined,
                accentColor: const Color(0xFF38BDF8),
                trailing: TextButton(
                  onPressed: () => setState(() => _journalSubTab = 1),
                  child: const Text(
                    'Tất cả ghi chú →',
                    style: TextStyle(
                      color: Color(0xFF38BDF8),
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              _notes.isEmpty
                  ? Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.06),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Colors.white.withOpacity(0.14),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Chưa có ghi chú nào. Tạo ghi chú để tích hợp vào việc cần làm!',
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.7),
                                fontSize: 13,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () => _openNoteEditor(),
                            child: const Text('+ Tạo'),
                          ),
                        ],
                      ),
                    )
                  : SizedBox(
                      height: 112,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        itemCount: _notes.length > 5 ? 5 : _notes.length,
                        itemBuilder: (context, idx) {
                          final note = _notes[idx];
                          final preview = _parseHtmlString(
                            note['content'] ?? '',
                          );
                          return GestureDetector(
                            onTap: () => _openNoteEditor(note),
                            child: Container(
                              width: 195,
                              margin: const EdgeInsets.only(right: 12),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.08),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: const Color(0xFF38BDF8)
                                      .withOpacity(0.3),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    note['title'] ?? 'Không tiêu đề',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Expanded(
                                    child: Text(
                                      preview.isEmpty
                                          ? 'Chưa có nội dung...'
                                          : preview,
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: Colors.white.withOpacity(0.65),
                                        fontSize: 12,
                                        height: 1.35,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatCard({
    required IconData icon,
    required Color color,
    required String value,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.08),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: color.withOpacity(0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 8),
            GlowingStatText(value: value, glowColor: color, fontSize: 19),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                color: Colors.white.withOpacity(0.68),
                fontSize: 11.5,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTodayEmptyPromptCard() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                const Color(0xFFF59E0B).withOpacity(0.22),
                const Color(0xFF6366F1).withOpacity(0.18),
              ],
            ),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: const Color(0xFFFBBF24).withOpacity(0.5),
              width: 1.3,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Hôm nay của bạn thế nào?',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Ghi lại hoạt động, lưu khoảnh khắc bằng hình ảnh và lập danh sách việc cần làm từ ghi chú.',
                style: TextStyle(
                  color: Colors.white.withOpacity(0.8),
                  fontSize: 13.5,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 14),
              ElevatedButton.icon(
                onPressed: () => _openJournalEditor(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFBBF24),
                  foregroundColor: const Color(0xFF0F172A),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.edit_calendar_rounded, size: 18),
                label: const Text(
                  'Bắt đầu viết nhật ký hôm nay',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildJournalCard(
    Map<String, dynamic> j, {
    bool isTodayHighlight = false,
  }) {
    final List<dynamic> images = j['images'] ?? [];
    final List<dynamic> todos = j['todos'] ?? [];
    final doneCount = todos.where((t) => t['is_done'] == true).length;
    final bool isPublic = j['visibility'] == 'public';

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Material(
            color: isTodayHighlight
                ? const Color(0xFFFBBF24).withOpacity(0.11)
                : Colors.white.withOpacity(0.09),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
              side: BorderSide(
                color: isTodayHighlight
                    ? const Color(0xFFFBBF24).withOpacity(0.55)
                    : Colors.white.withOpacity(0.2),
                width: isTodayHighlight ? 1.4 : 1,
              ),
            ),
            child: InkWell(
              onTap: () async {
                final changed = await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => JournalDetailScreen(initialJournal: j),
                  ),
                );
                if (changed == true) _loadData();
              },
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color:
                                (isTodayHighlight
                                        ? const Color(0xFFFBBF24)
                                        : const Color(0xFF38BDF8))
                                    .withOpacity(0.2),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            isTodayHighlight
                                ? 'HÔM NAY • ${j['entry_date']}'
                                : (j['entry_date'] ?? ''),
                            style: TextStyle(
                              color: isTodayHighlight
                                  ? const Color(0xFFFBBF24)
                                  : const Color(0xFF38BDF8),
                              fontWeight: FontWeight.bold,
                              fontSize: 11.5,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color:
                                (isPublic
                                        ? const Color(0xFF34D399)
                                        : Colors.white)
                                    .withOpacity(0.14),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isPublic
                                    ? Icons.public_rounded
                                    : Icons.lock_outline_rounded,
                                size: 11,
                                color: isPublic
                                    ? const Color(0xFF34D399)
                                    : Colors.white70,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                isPublic ? 'Công khai' : 'Riêng tư',
                                style: TextStyle(
                                  color: isPublic
                                      ? const Color(0xFF34D399)
                                      : Colors.white70,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '• ${j['mood'] ?? 'Tích cực'}',
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.75),
                              fontSize: 12,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            color: Colors.redAccent.shade100,
                            size: 20,
                          ),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          onPressed: () => _deleteJournal(j['id']),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      j['title'] ?? '',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if ((j['content'] ?? '').toString().isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        j['content'],
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.82),
                          fontSize: 14,
                          height: 1.4,
                        ),
                      ),
                    ],
                    if (images.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 78,
                        child: ListView.builder(
                          scrollDirection: Axis.horizontal,
                          itemCount: images.length,
                          itemBuilder: (context, imgIdx) {
                            final raw = images[imgIdx].toString();
                            return Container(
                              width: 78,
                              height: 78,
                              margin: const EdgeInsets.only(right: 8),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child:
                                  raw.startsWith('/uploads/') ||
                                      raw.startsWith('http')
                                  ? Image.network(
                                      ApiService.resolveImageUrl(raw),
                                      fit: BoxFit.cover,
                                    )
                                  : Image.memory(
                                      base64Decode(
                                        raw.contains(',')
                                            ? raw.split(',').last
                                            : raw,
                                      ),
                                      fit: BoxFit.cover,
                                    ),
                            );
                          },
                        ),
                      ),
                    ],
                    if (todos.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.24),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Việc cần làm ($doneCount/${todos.length})',
                              style: const TextStyle(
                                color: Color(0xFF34D399),
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 6),
                            ...todos.asMap().entries.map((entry) {
                              final tIdx = entry.key;
                              final t = entry.value;
                              final isDone = t['is_done'] == true;
                              return InkWell(
                                onTap: () => _toggleTodoInline(j, tIdx),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 3,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        isDone
                                            ? Icons.check_box_rounded
                                            : Icons
                                                  .check_box_outline_blank_rounded,
                                        size: 18,
                                        color: isDone
                                            ? const Color(0xFF34D399)
                                            : Colors.white60,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          t['text'] ?? '',
                                          style: TextStyle(
                                            color: isDone
                                                ? Colors.white38
                                                : Colors.white,
                                            fontSize: 13,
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
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNotesTab(bool isAdmin) {
    return SafeArea(
      child: RefreshIndicator(
        color: const Color(0xFF38BDF8),
        backgroundColor: const Color(0xFF1E1B4B),
        onRefresh: () async => await _loadData(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                  child: TextField(
                    controller: _searchController,
                    onChanged: _onSearchChanged,
                    style: const TextStyle(color: Colors.white, fontSize: 15),
                    decoration: InputDecoration(
                      hintText: 'Tìm kiếm theo tiêu đề hoặc nội dung...',
                      hintStyle: TextStyle(
                        color: Colors.white.withOpacity(0.45),
                      ),
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        color: Color(0xFF38BDF8),
                      ),
                      suffixIcon: _isSearching
                          ? const Padding(
                              padding: EdgeInsets.all(14),
                              child: SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Color(0xFF38BDF8),
                                ),
                              ),
                            )
                          : (_searchController.text.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(
                                      Icons.close_rounded,
                                      color: Colors.white70,
                                      size: 20,
                                    ),
                                    onPressed: () {
                                      _searchController.clear();
                                      _onSearchChanged('');
                                    },
                                  )
                                : null),
                      filled: true,
                      fillColor: Colors.white.withOpacity(0.09),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18),
                        borderSide: BorderSide(
                          color: Colors.white.withOpacity(0.2),
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18),
                        borderSide: const BorderSide(
                          color: Color(0xFF38BDF8),
                          width: 1.6,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              GlassSectionHeader(
                title: isAdmin
                    ? 'Tất cả ghi chú hệ thống'
                    : 'Danh sách ghi chú',
                icon: Icons.sticky_note_2_rounded,
                accentColor: const Color(0xFF38BDF8),
                trailing: GlowingStatText(
                  value: '${_notes.length}',
                  glowColor: const Color(0xFF38BDF8),
                  fontSize: 17,
                ),
              ),
              const SizedBox(height: 12),

              if (_notes.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(28),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.07),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: Colors.white.withOpacity(0.18)),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        Icons.note_alt_outlined,
                        size: 54,
                        color: Colors.white.withOpacity(0.35),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Chưa có ghi chú nào',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.8),
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                )
              else
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _notes.length,
                  itemBuilder: (context, index) {
                    final note = _notes[index];
                    final preview = _parseHtmlString(note['content'] ?? '');

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                          child: Material(
                            color: Colors.white.withOpacity(0.09),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                              side: BorderSide(
                                color: Colors.white.withOpacity(0.18),
                              ),
                            ),
                            child: InkWell(
                              onTap: () => _openNoteEditor(note),
                              child: Padding(
                                padding: const EdgeInsets.all(15),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            note['title'] ?? 'Không tiêu đề',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 16,
                                              fontWeight: FontWeight.bold,
                                              shadows: [
                                                Shadow(
                                                  color: Colors.black
                                                      .withOpacity(0.45),
                                                  blurRadius: 6,
                                                  offset: const Offset(0, 2),
                                                ),
                                              ],
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          if (preview.isNotEmpty) ...[
                                            const SizedBox(height: 5),
                                            Text(
                                              preview,
                                              style: TextStyle(
                                                color: Colors.white.withOpacity(
                                                  0.75,
                                                ),
                                                fontSize: 13.5,
                                                height: 1.35,
                                              ),
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ],
                                          if (isAdmin &&
                                              note['author'] != null) ...[
                                            const SizedBox(height: 6),
                                            Text(
                                              'Tác giả: ${note['author']}',
                                              style: TextStyle(
                                                color: const Color(0xFF38BDF8),
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w600,
                                                shadows: [
                                                  Shadow(
                                                    color: const Color(
                                                      0xFF38BDF8,
                                                    ).withOpacity(0.45),
                                                    blurRadius: 8,
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      icon: Icon(
                                        Icons.delete_outline_rounded,
                                        color: Colors.redAccent.shade100,
                                      ),
                                      onPressed: () => _deleteNote(note['id']),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProfileTab(
    String username,
    String email,
    String role,
    bool isAdmin,
  ) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(26),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(color: Colors.white.withOpacity(0.22)),
                  ),
                  child: Column(
                    children: [
                      GestureDetector(
                        onTap: _pickAndCropAvatar,
                        child: Stack(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(3),
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  colors: [
                                    Color(0xFFFBBF24),
                                    Color(0xFF38BDF8),
                                  ],
                                ),
                              ),
                              child: CircleAvatar(
                                radius: 46,
                                backgroundColor: const Color(0xFF0F172A),
                                backgroundImage: _getAvatarImageProvider(
                                  _userProfile?['avatar'],
                                  username,
                                ),
                              ),
                            ),
                            Positioned(
                              bottom: 0,
                              right: 0,
                              child: Container(
                                padding: const EdgeInsets.all(7),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF0284C7),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: const Color(0xFF0F172A),
                                    width: 2,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.camera_alt_rounded,
                                  size: 16,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      GradientGlassText(
                        username,
                        colors: const [
                          Colors.white,
                          Color(0xFFFDE68A),
                          Color(0xFF38BDF8),
                        ],
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.3,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        email,
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.75),
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: isAdmin
                                ? [Colors.pinkAccent, Colors.deepOrangeAccent]
                                : [
                                    const Color(0xFF0284C7),
                                    const Color(0xFF6366F1),
                                  ],
                          ),
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              color:
                                  (isAdmin
                                          ? Colors.pinkAccent
                                          : const Color(0xFF38BDF8))
                                      .withOpacity(0.4),
                              blurRadius: 10,
                            ),
                          ],
                        ),
                        child: Text(
                          role.toString().toUpperCase(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          vertical: 12,
                          horizontal: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.22),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.12),
                          ),
                        ),
                        child: Row(
                          children: [
                            // 1. Nhật ký -> Chuyển về màn hình Nhật ký (_currentTab = 1)
                            // 1. Nhật ký -> Chuyển về màn hình Nhật ký (_currentTab = 1, _journalSubTab = 0)
                            Expanded(
                              child: InkWell(
                                onTap: () => setState(() {
                                  _currentTab = 1;
                                  _journalSubTab = 0;
                                }),
                                borderRadius: BorderRadius.circular(12),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 4,
                                  ),
                                  child: Column(
                                    children: [
                                      GlowingStatText(
                                        value:
                                            '${_userProfile?['journals_count'] ?? _journals.length}',
                                        glowColor: const Color(0xFFFBBF24),
                                        fontSize: 19,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Nhật ký',
                                        style: TextStyle(
                                          color: Colors.white.withOpacity(0.7),
                                          fontSize: 11.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            Container(
                              width: 1,
                              height: 32,
                              color: Colors.white.withOpacity(0.16),
                            ),

                            // 2. Người theo dõi -> Hiển thị những ai đang theo dõi hồ sơ này
                            Expanded(
                              child: InkWell(
                                onTap: () =>
                                    _openFollowListSheet(isFollowers: true),
                                borderRadius: BorderRadius.circular(12),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 4,
                                  ),
                                  child: Column(
                                    children: [
                                      GlowingStatText(
                                        value:
                                            '${_userProfile?['followers_count'] ?? 0}',
                                        glowColor: const Color(0xFF34D399),
                                        fontSize: 19,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Người theo dõi',
                                        style: TextStyle(
                                          color: Colors.white.withOpacity(0.7),
                                          fontSize: 11.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            Container(
                              width: 1,
                              height: 32,
                              color: Colors.white.withOpacity(0.16),
                            ),

                            // 3. Đang theo dõi -> Hiển thị các tài khoản mà hồ sơ này đã theo dõi
                            Expanded(
                              child: InkWell(
                                onTap: () =>
                                    _openFollowListSheet(isFollowers: false),
                                borderRadius: BorderRadius.circular(12),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 4,
                                  ),
                                  child: Column(
                                    children: [
                                      GlowingStatText(
                                        value:
                                            '${_userProfile?['following_count'] ?? 0}',
                                        glowColor: const Color(0xFF38BDF8),
                                        fontSize: 19,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Đang theo dõi',
                                        style: TextStyle(
                                          color: Colors.white.withOpacity(0.7),
                                          fontSize: 11.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),

            const GlassSectionHeader(
              title: 'Cài đặt tài khoản',
              icon: Icons.manage_accounts_rounded,
              accentColor: Color(0xFF38BDF8),
            ),
            const SizedBox(height: 12),

            _buildProfileMenuTile(
              icon: Icons.account_circle_outlined,
              color: const Color(0xFFFBBF24),
              title: 'Đổi ảnh đại diện',
              subtitle: 'Tải lên và cắt ảnh đại diện cá nhân',
              onTap: _pickAndCropAvatar,
            ),
            _buildProfileMenuTile(
              icon: Icons.lock_reset_rounded,
              color: const Color(0xFF38BDF8),
              title: 'Đổi mật khẩu',
              subtitle: 'Cập nhật mật khẩu bảo vệ tài khoản',
              onTap: _showChangePasswordBottomSheet,
            ),
            if (isAdmin)
              _buildProfileMenuTile(
                icon: Icons.person_add_alt_1_rounded,
                color: const Color(0xFF34D399),
                title: 'Thêm tài khoản mới',
                subtitle: 'Tạo tài khoản User hoặc Admin (Quản trị viên)',
                onTap: _showCreateUserBottomSheet,
              ),
            _buildProfileMenuTile(
              icon: Icons.logout_rounded,
              color: Colors.redAccent.shade100,
              title: 'Đăng xuất',
              subtitle: 'Thoát khỏi phiên đăng nhập hiện tại',
              onTap: _handleLogout,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileMenuTile({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white.withOpacity(0.08),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: Colors.white.withOpacity(0.16)),
        ),
        child: ListTile(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          leading: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withOpacity(0.18),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          title: Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 15,
            ),
          ),
          subtitle: Text(
            subtitle,
            style: TextStyle(
              color: Colors.white.withOpacity(0.65),
              fontSize: 12.5,
            ),
          ),
          trailing: const Icon(
            Icons.chevron_right_rounded,
            color: Colors.white54,
          ),
          onTap: onTap,
        ),
      ),
    );
  }

  Widget _buildGlassAppBarAction({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
    Color iconColor = Colors.white,
  }) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.14),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white.withOpacity(0.25)),
        ),
        child: Icon(icon, size: 19, color: iconColor),
      ),
    );
  }

  Widget _buildGlowOrb(double size, Color color) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [color, color.withOpacity(0.0)]),
      ),
    );
  }

  Widget _buildModalTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    bool obscureText = false,
  }) {
    return TextField(
      controller: controller,
      obscureText: obscureText,
      style: const TextStyle(color: Colors.white, fontSize: 15),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: Colors.white.withOpacity(0.8)),
        prefixIcon: Icon(icon, color: const Color(0xFF38BDF8)),
        filled: true,
        fillColor: Colors.white.withOpacity(0.08),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.white.withOpacity(0.2)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFF38BDF8), width: 1.8),
        ),
      ),
    );
  }

  Widget _buildGradientActionButton({
    required String label,
    required List<Color> colors,
    required VoidCallback onPressed,
  }) {
    return Container(
      width: double.infinity,
      height: 50,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        gradient: LinearGradient(colors: colors),
        boxShadow: [
          BoxShadow(
            color: colors.last.withOpacity(0.4),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 15,
            letterSpacing: 0.6,
          ),
        ),
      ),
    );
  }

  void _openFollowListSheet({required bool isFollowers}) {
    final int? userId = _userProfile?['id'];
    if (userId == null) return;

    List users = [];
    bool isLoading = true;
    bool hasLoaded = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1E1B4B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          if (!hasLoaded) {
            hasLoaded = true;
            final loader = isFollowers
                ? _apiService.getUserFollowers(userId)
                : _apiService.getUserFollowing(userId);
            loader.then((list) {
              if (ctx.mounted) {
                setModalState(() {
                  users = list is List ? list : [];
                  isLoading = false;
                });
              }
            });
          }

          return Container(
            height: MediaQuery.of(ctx).size.height * 0.65,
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
                    Icon(
                      isFollowers
                          ? Icons.people_alt_rounded
                          : Icons.person_add_alt_1_rounded,
                      color: const Color(0xFF38BDF8),
                      size: 22,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        isFollowers ? 'Người theo dõi' : 'Đang theo dõi',
                        style: const TextStyle(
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
                  child: isLoading
                      ? const Center(
                          child: CircularProgressIndicator(
                            color: Color(0xFF34D399),
                          ),
                        )
                      : users.isEmpty
                      ? Center(
                          child: Text(
                            isFollowers
                                ? 'Chưa có ai theo dõi hồ sơ này.'
                                : 'Bạn chưa theo dõi tài khoản nào.',
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.6),
                              fontSize: 14,
                            ),
                          ),
                        )
                      : ListView.builder(
                          itemCount: users.length,
                          itemBuilder: (context, idx) {
                            final u = users[idx];
                            final uname = u['username'] ?? 'Thành viên';
                            final avatarStr = (u['avatar'] ?? '').toString();

                            ImageProvider avatarProvider;
                            if (avatarStr.startsWith('http') ||
                                avatarStr.startsWith('/uploads/')) {
                              avatarProvider = NetworkImage(
                                ApiService.resolveImageUrl(avatarStr),
                              );
                            } else if (avatarStr.isNotEmpty) {
                              final b64 = avatarStr.contains(',')
                                  ? avatarStr.split(',').last
                                  : avatarStr;
                              avatarProvider = MemoryImage(base64Decode(b64));
                            } else {
                              avatarProvider = NetworkImage(
                                'https://ui-avatars.com/api/?name=${Uri.encodeComponent(uname)}&background=0284C7&color=fff&size=128',
                              );
                            }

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
                                  onTap: () {
                                    Navigator.pop(ctx);
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => PublicProfileScreen(
                                          userId: u['id'],
                                          initialUsername: uname,
                                          initialAvatar: u['avatar'],
                                        ),
                                      ),
                                    ).then((_) => _loadData());
                                  },
                                  leading: CircleAvatar(
                                    radius: 21,
                                    backgroundColor: const Color(0xFF0F172A),
                                    backgroundImage: avatarProvider,
                                  ),
                                  title: Text(
                                    uname,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14.5,
                                    ),
                                  ),
                                  trailing: const Icon(
                                    Icons.chevron_right_rounded,
                                    color: Colors.white54,
                                  ),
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
}
