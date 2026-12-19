import 'dart:convert';
import 'dart:ui';

import 'package:flutter/material.dart';
import '../services/api_service.dart';
import 'journal_editor_screen.dart';
import 'public_profile_screen.dart';
import '../widgets/journal_comments_sheet.dart';

class JournalDetailScreen extends StatefulWidget {
  final Map<String, dynamic> initialJournal;

  const JournalDetailScreen({super.key, required this.initialJournal});

  @override
  State<JournalDetailScreen> createState() => _JournalDetailScreenState();
}

class _JournalDetailScreenState extends State<JournalDetailScreen> {
  final _apiService = ApiService();

  late Map<String, dynamic> _journal;
  List<dynamic> _comments = [];
  bool _isLoadingComments = true;
  bool _hasChanged = false;

  @override
  void initState() {
    super.initState();
    _journal = Map<String, dynamic>.from(widget.initialJournal);
    _fetchAll();
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _fetchAll() async {
    final int journalId = _journal['id'];
    final detailRes = await _apiService.getJournalDetail(journalId);
    final commentsRes = await _apiService.getJournalComments(journalId);

    if (!mounted) return;
    setState(() {
      if (detailRes['success'] == true && detailRes['data'] != null) {
        _journal = Map<String, dynamic>.from(detailRes['data']);
      }
      _comments = commentsRes is List ? commentsRes : [];
      _isLoadingComments = false;
    });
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

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor:
              isError ? Colors.redAccent.shade700 : Colors.teal.shade600,
        ),
      );
  }

  // Thả tim / Bỏ thích
  Future<void> _toggleLike() async {
    final bool prevLiked = _journal['is_liked'] == true;
    final int prevCount = _journal['likes_count'] ?? 0;

    setState(() {
      _journal['is_liked'] = !prevLiked;
      _journal['likes_count'] = prevLiked ? prevCount - 1 : prevCount + 1;
      _hasChanged = true;
    });

    final res = await _apiService.toggleJournalReaction(_journal['id']);
    if (!mounted) return;
    if (res['success'] == true) {
      setState(() {
        _journal['is_liked'] = res['is_liked'];
        _journal['likes_count'] = res['likes_count'];
      });
    } else {
      setState(() {
        _journal['is_liked'] = prevLiked;
        _journal['likes_count'] = prevCount;
      });
    }
  }

  // Mở danh sách các tài khoản đã thích bài viết
  void _openLikersSheet() {
    List likers = [];
    bool loading = true;
    bool loaded = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1E1B4B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          if (!loaded) {
            loaded = true;
            _apiService.getJournalLikers(_journal['id']).then((list) {
              if (ctx.mounted) {
                setModalState(() {
                  likers = list is List ? list : [];
                  loading = false;
                });
              }
            });
          }

          return Container(
            height: MediaQuery.of(ctx).size.height * 0.58,
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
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
                      Icons.favorite_rounded,
                      color: Colors.pinkAccent,
                      size: 22,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Người đã thích (${_journal['likes_count'] ?? 0})',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close_rounded,
                          color: Colors.white70),
                    ),
                  ],
                ),
                Divider(color: Colors.white.withOpacity(0.15)),
                Expanded(
                  child: loading
                      ? const Center(
                          child: CircularProgressIndicator(
                            color: Color(0xFF34D399),
                          ),
                        )
                      : likers.isEmpty
                          ? Center(
                              child: Text(
                                'Chưa có lượt thích nào.',
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.6),
                                ),
                              ),
                            )
                          : ListView.builder(
                              itemCount: likers.length,
                              itemBuilder: (_, idx) {
                                final u = likers[idx];
                                final uname = u['username'] ?? 'Thành viên';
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
                                        if (u['id'] != null) {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  PublicProfileScreen(
                                                userId: u['id'],
                                                initialUsername: uname,
                                                initialAvatar: u['avatar'],
                                              ),
                                            ),
                                          );
                                        }
                                      },
                                      leading: CircleAvatar(
                                        radius: 20,
                                        backgroundImage: _resolveAvatar(
                                          u['avatar'],
                                          uname,
                                        ),
                                      ),
                                      title: Text(
                                        uname,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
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

  void _openCommentsSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => JournalCommentsSheet(
        journalId: _journal['id'],
        journalTitle: _journal['title'] ?? '',
        onCommentsChanged: () {
          if (mounted) {
            setState(() => _hasChanged = true);
            _fetchAll();
          }
        },
      ),
    );
  }

  // Hộp thoại sửa bình luận của bản thân
  void _showEditCommentDialog(Map<String, dynamic> comment) {
    final editCtrl = TextEditingController(text: comment['content'] ?? '');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1B4B),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: Colors.white.withOpacity(0.2)),
        ),
        title: const Text(
          'Chỉnh sửa bình luận',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: TextField(
          controller: editCtrl,
          maxLines: 3,
          autofocus: true,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            filled: true,
            fillColor: Colors.white.withOpacity(0.08),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Hủy', style: TextStyle(color: Colors.white70)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF34D399),
              foregroundColor: const Color(0xFF0F172A),
            ),
            onPressed: () async {
              final updated = editCtrl.text.trim();
              if (updated.isEmpty) return;
              Navigator.pop(ctx);
              final res =
                  await _apiService.updateComment(comment['id'], updated);
              if (!mounted) return;
              if (res['success'] == true) {
                _hasChanged = true;
                _showSnack('Đã cập nhật bình luận');
                _fetchAll();
              } else {
                _showSnack(res['message'] ?? 'Lỗi cập nhật', isError: true);
              }
            },
            child: const Text('Lưu',
                style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  // Xóa bình luận (bản thân hoặc chủ bài viết)
  Future<void> _confirmDeleteComment(int commentId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1B4B),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: Colors.white.withOpacity(0.2)),
        ),
        title: const Text(
          'Xóa bình luận',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Bạn có chắc chắn muốn xóa bình luận này không?',
          style: TextStyle(color: Colors.white.withOpacity(0.8)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy', style: TextStyle(color: Colors.white70)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent.shade700,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Xóa', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      final res = await _apiService.deleteComment(commentId);
      if (!mounted) return;
      if (res['success'] == true) {
        _hasChanged = true;
        _showSnack('Đã xóa bình luận');
        _fetchAll();
      } else {
        _showSnack(res['message'] ?? 'Không thể xóa bình luận', isError: true);
      }
    }
  }

  // Chủ sở hữu chỉnh sửa nhật ký
  Future<void> _editJournal() async {
    final updated = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => JournalEditorScreen(journal: _journal),
      ),
    );
    if (updated == true) {
      _hasChanged = true;
      _fetchAll();
    }
  }

  // Chủ sở hữu xóa nhật ký
  Future<void> _deleteJournal() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1B4B),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: Colors.white.withOpacity(0.2)),
        ),
        title: const Text(
          'Xóa trang nhật ký',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Hành động này sẽ xóa vĩnh viễn nhật ký cùng toàn bộ bình luận và lượt thích.',
          style: TextStyle(color: Colors.white.withOpacity(0.8)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy', style: TextStyle(color: Colors.white70)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent.shade700,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Xóa', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      final res = await _apiService.deleteJournal(_journal['id']);
      if (!mounted) return;
      if (res['success'] == true) {
        _showSnack('Đã xóa nhật ký');
        Navigator.pop(context, true);
      } else {
        _showSnack(res['message'] ?? 'Không thể xóa nhật ký', isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isOwner = _journal['is_owner'] == true;
    final author = _journal['author'] as Map<String, dynamic>? ?? {};
    final String authorName =
        author['username'] ?? _journal['author_name'] ?? 'Tác giả';
    final dynamic authorAvatar = author['avatar'] ?? _journal['author_avatar'];
    final int? authorId = author['id'] ?? _journal['user_id'];

    final List<dynamic> images = _journal['images'] ?? [];
    final List<dynamic> todos = _journal['todos'] ?? [];
    final bool isPublic = _journal['visibility'] == 'public';
    final bool isLiked = _journal['is_liked'] == true;
    final int likesCount = _journal['likes_count'] ?? 0;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _hasChanged);
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF0F172A),
        appBar: AppBar(
          backgroundColor: const Color(0xFF0F172A),
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded,
                color: Colors.white),
            onPressed: () => Navigator.pop(context, _hasChanged),
          ),
          title: const Text(
            'Chi tiết Nhật ký',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
          ),
          actions: [
            if (isOwner) ...[
              IconButton(
                tooltip: 'Chỉnh sửa nhật ký',
                icon: const Icon(Icons.edit_note_rounded,
                    color: Color(0xFFFBBF24), size: 26),
                onPressed: _editJournal,
              ),
              IconButton(
                tooltip: 'Xóa nhật ký',
                icon: Icon(Icons.delete_outline_rounded,
                    color: Colors.redAccent.shade100, size: 23),
                onPressed: _deleteJournal,
              ),
            ],
            const SizedBox(width: 6),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              child: RefreshIndicator(
                onRefresh: _fetchAll,
                color: const Color(0xFF34D399),
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Thẻ nội dung chính của nhật ký
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.18),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Thông tin tác giả + Ngày + Chế độ hiển thị
                            Row(
                              children: [
                                GestureDetector(
                                  onTap: authorId == null
                                      ? null
                                      : () => Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  PublicProfileScreen(
                                                userId: authorId,
                                                initialUsername: authorName,
                                                initialAvatar: authorAvatar,
                                              ),
                                            ),
                                          ),
                                  child: Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 21,
                                        backgroundImage: _resolveAvatar(
                                            authorAvatar, authorName),
                                      ),
                                      const SizedBox(width: 10),
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            authorName,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 15,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text('${_journal['entry_date'] ?? ''} • ${_journal['mood'] ?? 'Tích cực'}',
                                            style: TextStyle(
                                              color: Colors.white
                                                  .withOpacity(0.65),
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                const Spacer(),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: (isPublic
                                            ? const Color(0xFF34D399)
                                            : Colors.white)
                                        .withOpacity(0.15),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        isPublic
                                            ? Icons.public_rounded
                                            : Icons.lock_outline_rounded,
                                        size: 13,
                                        color: isPublic
                                            ? const Color(0xFF34D399)
                                            : Colors.white70,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        isPublic ? 'Công khai' : 'Riêng tư',
                                        style: TextStyle(
                                          color: isPublic
                                              ? const Color(0xFF34D399)
                                              : Colors.white70,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),

                            // Tiêu đề đầy đủ
                            Text(
                              _journal['title'] ?? '',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                height: 1.3,
                              ),
                            ),

                            // Nội dung đầy đủ (không cắt dòng)
                            if ((_journal['content'] ?? '')
                                .toString()
                                .isNotEmpty) ...[
                              const SizedBox(height: 12),
                              Text(
                                _journal['content'],
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.88),
                                  fontSize: 15,
                                  height: 1.55,
                                ),
                              ),
                            ],

                            // Danh sách hình ảnh đính kèm
                            if (images.isNotEmpty) ...[
                              const SizedBox(height: 16),
                              SizedBox(
                                height: 180,
                                child: ListView.builder(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: images.length,
                                  itemBuilder: (_, idx) {
                                    final raw = images[idx].toString();
                                    return Container(
                                      width: 220,
                                      margin: const EdgeInsets.only(right: 10),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(16),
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

                            // Danh sách việc cần làm
                            if (todos.isNotEmpty) ...[
                              const SizedBox(height: 16),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.black.withOpacity(0.24),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Danh sách việc cần làm',
                                      style: TextStyle(
                                        color: Color(0xFF34D399),
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    ...todos.map((t) {
                                      final done = t['is_done'] == true;
                                      return Padding(
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 3),
                                        child: Row(
                                          children: [
                                            Icon(
                                              done
                                                  ? Icons.check_box_rounded
                                                  : Icons
                                                      .check_box_outline_blank_rounded,
                                              size: 18,
                                              color: done
                                                  ? const Color(0xFF34D399)
                                                  : Colors.white60,
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                t['text'] ?? '',
                                                style: TextStyle(
                                                  color: done
                                                      ? Colors.white38
                                                      : Colors.white,
                                                  decoration: done
                                                      ? TextDecoration
                                                          .lineThrough
                                                      : null,
                                                ),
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

                            const SizedBox(height: 16),
                            Divider(color: Colors.white.withOpacity(0.14)),

                            // Thanh tương tác: Nút Thích + Bấm xem danh sách người đã thích
                            Row(
                              children: [
                                InkWell(
                                  onTap: _toggleLike,
                                  borderRadius: BorderRadius.circular(12),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 6,
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          isLiked
                                              ? Icons.favorite_rounded
                                              : Icons.favorite_border_rounded,
                                          color: isLiked
                                              ? Colors.pinkAccent
                                              : Colors.white70,
                                          size: 22,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          isLiked ? 'Đã thích' : 'Thích',
                                          style: TextStyle(
                                            color: isLiked
                                                ? Colors.pinkAccent
                                                : Colors.white70,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                InkWell(
                                  onTap: _openLikersSheet,
                                  borderRadius: BorderRadius.circular(12),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withOpacity(0.08),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      '$likesCount lượt thích ›',
                                      style: const TextStyle(
                                        color: Color(0xFF38BDF8),
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                InkWell(
                                  onTap: _openCommentsSheet,
                                  borderRadius: BorderRadius.circular(10),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 4,
                                    ),
                                    child: Text(
                                      '${_comments.length} bình luận ›',
                                      style: TextStyle(
                                        color: Colors.white.withOpacity(0.75),
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Khu vực Bình luận
                      const Text(
                        'Bình luận',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),

                      if (_isLoadingComments)
                        const Center(
                          child: Padding(
                            padding: EdgeInsets.all(20),
                            child: CircularProgressIndicator(
                              color: Color(0xFF34D399),
                            ),
                          ),
                        )
                      else if (_comments.isEmpty)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.05),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Text(
                            'Chưa có bình luận nào. Hãy là người đầu tiên chia sẻ cảm nghĩ!',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.6),
                              fontSize: 13.5,
                            ),
                          ),
                        )
                      else
..._comments.map((c) {
                        final cAuthor =
                            c['author'] as Map<String, dynamic>? ?? {};
                        final String cName = c['username'] ??
                            cAuthor['username'] ??
                            'Thành viên';
                        final dynamic cAvatar =
                            c['avatar'] ?? cAuthor['avatar'];
                        final String cType = c['comment_type'] ?? 'text';
                        final bool isMine = c['is_mine'] == true;
                        final bool canDelete =
                            c['can_delete'] == true || isMine || isOwner;
                        final String? reaction = c['reaction'];
                        final Map<String, dynamic>? replyTo = c['reply_to'];

                        return GestureDetector(
                          onTap: _openCommentsSheet,
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.07),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: Colors.white.withOpacity(0.12),
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                CircleAvatar(
                                  radius: 17,
                                  backgroundImage:
                                      _resolveAvatar(cAvatar, cName),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Text(
                                            cName,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 13.5,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              c['is_edited'] == true
                                                  ? '${c['created_at'] ?? ''} • đã sửa'
                                                  : (c['created_at'] ?? ''),
                                              style: TextStyle(
                                                color: Colors.white
                                                    .withOpacity(0.45),
                                                fontSize: 11,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          if (reaction != null)
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 6,
                                                vertical: 2,
                                              ),
                                              decoration: BoxDecoration(
                                                color: Colors.white
                                                    .withOpacity(0.1),
                                                borderRadius:
                                                    BorderRadius.circular(
                                                        10),
                                              ),
                                              child: Text(
                                                reaction,
                                                style: const TextStyle(
                                                    fontSize: 12),
                                              ),
                                            ),
                                        ],
                                      ),
                                      if (replyTo != null) ...[
                                        const SizedBox(height: 5),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.black
                                                .withOpacity(0.24),
                                            borderRadius:
                                                BorderRadius.circular(8),
                                            border: const Border(
                                              left: BorderSide(
                                                color: Color(0xFF38BDF8),
                                                width: 2,
                                              ),
                                            ),
                                          ),
                                          child: Text(
                                            '${replyTo['username']}: ${replyTo['content']}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.white70,
                                              fontSize: 11.5,
                                            ),
                                          ),
                                        ),
                                      ],
                                      const SizedBox(height: 5),
                                      if (cType == 'sticker')
                                        Text(
                                          c['content'] ?? '😊',
                                          style:
                                              const TextStyle(fontSize: 44),
                                        )
                                      else if ((cType == 'image' ||
                                              cType == 'gif') &&
                                          c['image_url'] != null)
                                        ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          child: Image.network(
                                            ApiService.resolveImageUrl(
                                                c['image_url']),
                                            width: 190,
                                            fit: BoxFit.cover,
                                          ),
                                        )
                                      else if (cType == 'audio' &&
                                          c['audio_url'] != null)
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                              Icons.graphic_eq_rounded,
                                              color: Color(0xFF34D399),
                                              size: 20,
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              'Bình luận thoại • ${c['audio_duration'] ?? 0}s (Nhấn để nghe)',
                                              style: const TextStyle(
                                                color: Color(0xFF34D399),
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        )
                                      else
                                        Text(
                                          c['content'] ?? '',
                                          style: TextStyle(
                                            color: Colors.white
                                                .withOpacity(0.9),
                                            fontSize: 14,
                                            height: 1.35,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                if (isMine || canDelete)
                                  PopupMenuButton<String>(
                                    icon: const Icon(
                                      Icons.more_vert_rounded,
                                      color: Colors.white60,
                                      size: 19,
                                    ),
                                    color: const Color(0xFF1E1B4B),
                                    onSelected: (val) {
                                      if (val == 'edit') {
                                        _showEditCommentDialog(c);
                                      } else if (val == 'delete') {
                                        _confirmDeleteComment(c['id']);
                                      }
                                    },
                                    itemBuilder: (_) => [
                                      if (isMine && cType == 'text')
                                        const PopupMenuItem(
                                          value: 'edit',
                                          child: Row(
                                            children: [
                                              Icon(Icons.edit_rounded,
                                                  size: 17,
                                                  color: Color(0xFF38BDF8)),
                                              SizedBox(width: 8),
                                              Text('Chỉnh sửa',
                                                  style: TextStyle(
                                                      color: Colors.white)),
                                            ],
                                          ),
                                        ),
                                      if (canDelete)
                                        const PopupMenuItem(
                                          value: 'delete',
                                          child: Row(
                                            children: [
                                              Icon(
                                                  Icons
                                                      .delete_outline_rounded,
                                                  size: 17,
                                                  color: Colors.redAccent),
                                              SizedBox(width: 8),
                                              Text('Xóa bình luận',
                                                  style: TextStyle(
                                                      color:
                                                          Colors.redAccent)),
                                            ],
                                          ),
                                        ),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ),
            ),

            // Thanh mở khung bình luận đa phương tiện ở đáy màn hình
            SafeArea(
              top: false,
              child: GestureDetector(
                onTap: _openCommentsSheet,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E1B4B),
                    border: Border(
                      top: BorderSide(color: Colors.white.withOpacity(0.15)),
                    ),
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: Colors.white.withOpacity(0.14),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.image_rounded,
                            color: Color(0xFF38BDF8), size: 20),
                        const SizedBox(width: 8),
                        const Icon(Icons.mic_rounded,
                            color: Color(0xFF34D399), size: 20),
                        const SizedBox(width: 8),
                        const Icon(Icons.emoji_emotions_rounded,
                            color: Color(0xFFFBBF24), size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Viết bình luận, gửi ảnh, thoại, sticker...',
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.55),
                              fontSize: 13.5,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const Icon(Icons.send_rounded,
                            color: Color(0xFF34D399), size: 19),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}