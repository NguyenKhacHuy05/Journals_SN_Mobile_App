import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../services/api_service.dart';
import '../screens/public_profile_screen.dart';

class JournalCommentsSheet extends StatefulWidget {
  final int journalId;
  final String journalTitle;
  final VoidCallback? onCommentsChanged;

  const JournalCommentsSheet({
    super.key,
    required this.journalId,
    required this.journalTitle,
    this.onCommentsChanged,
  });

  @override
  State<JournalCommentsSheet> createState() => _JournalCommentsSheetState();
}

class _JournalCommentsSheetState extends State<JournalCommentsSheet> {
  final _apiService = ApiService();
  final _commentCtrl = TextEditingController();
  final _imagePicker = ImagePicker();

  final AudioRecorder _audioRecorder = AudioRecorder();
  final AudioPlayer _audioPlayer = AudioPlayer();
  bool _isRecording = false;
  int _recordSeconds = 0;
  Timer? _recordTimer;
  int? _playingCommentId;

  Map<String, dynamic>? _replyingTo;
  Map<String, dynamic>? _editingComment;

  var _comments = [];
  bool _isLoading = true;
  bool _isSending = false;

  static const _stickerPack = [
    {'icon': '🥳', 'label': 'Chúc mừng'},
    {'icon': '🥰', 'label': 'Yêu thương'},
    {'icon': '🤣', 'label': 'Cười xỉu'},
    {'icon': '😭', 'label': 'Khóc ròng'},
    {'icon': '🥺', 'label': 'Năn nỉ'},
    {'icon': '🔥', 'label': 'Cháy quá'},
    {'icon': '👏', 'label': 'Vỗ tay'},
    {'icon': '💯', 'label': 'Chuẩn 100'},
    {'icon': '🎉', 'label': 'Tiệc tùng'},
    {'icon': '💪', 'label': 'Cố lên'},
    {'icon': '🫶', 'label': 'Thả tim'},
    {'icon': '☕', 'label': 'Nghỉ ngơi'},
  ];

  static const _presetGifs = [
    {
      'tag': 'xin chao hello hi vay tay',
      'url': 'https://media.giphy.com/media/hvRJCLFzcasrR4ia7z/giphy.gif',
    },
    {
      'tag': 'cam on thank you tim heart',
      'url': 'https://media.giphy.com/media/26gsjCZpPolPr3sBy/giphy.gif',
    },
    {
      'tag': 'cuoi haha lol vui',
      'url': 'https://media.giphy.com/media/10JhviFuU2gWD6/giphy.gif',
    },
    {
      'tag': 'vo tay clap chuc mung',
      'url': 'https://media.giphy.com/media/7yOwB85TiTDhHBtu0m/giphy.gif',
    },
    {
      'tag': 'ok dong y tuyet voi',
      'url': 'https://media.giphy.com/media/3o7abKhOpu0NwenH3O/giphy.gif',
    },
    {
      'tag': 'co len fighting cat meo',
      'url': 'https://media.giphy.com/media/JIX9t2j0ZTN9S/giphy.gif',
    },
  ];

  @override
  void initState() {
    super.initState();
    _loadComments();
    _audioPlayer.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _playingCommentId = null);
    });
  }

  @override
  void dispose() {
    _recordTimer?.cancel();
    _audioRecorder.dispose();
    _audioPlayer.dispose();
    _commentCtrl.dispose();
    super.dispose();
  }

  _loadComments() async {
    setState(() => _isLoading = true);
    final list = await _apiService.getJournalComments(widget.journalId);
    if (!mounted) return;
    setState(() {
      _comments = list is List ? list : [];
      _isLoading = false;
    });
  }

  _submitComment() async {
    final text = _commentCtrl.text.trim();
    if (text.isEmpty || _isSending) return;

    // Chế độ chỉnh sửa bình luận
    if (_editingComment != null) {
      final targetId = _editingComment!['id'];
      setState(() {
        _isSending = true;
        _editingComment = null;
      });
      _commentCtrl.clear();

      final res = await _apiService.updateComment(targetId, text);
      if (!mounted) return;
      setState(() => _isSending = false);
      if (res is Map && res['success'] == true) {
        setState(() {
          final idx = _comments.indexWhere((c) => c['id'] == targetId);
          if (idx != -1) _comments[idx] = res['data'];
        });
      }
      return;
    }

    // Đăng bình luận mới
    final replyId = _replyingTo?['id'];
    setState(() {
      _isSending = true;
      _replyingTo = null;
    });
    _commentCtrl.clear();

    final res = await _apiService.addJournalComment(
      widget.journalId,
      text,
      commentType: 'text',
      replyToId: replyId,
    );
    if (!mounted) return;
    setState(() => _isSending = false);

    if (res is Map && res['success'] == true) {
      setState(() => _comments.add(res['data']));
      widget.onCommentsChanged?.call();
    }
  }

  _pickAndSendImage(ImageSource source) async {
    try {
      final XFile? picked = await _imagePicker.pickImage(
        source: source,
        imageQuality: 78,
        maxWidth: 1280,
      );
      if (picked == null) return;

      final bytes = await picked.readAsBytes();
      final b64 = 'data:image/jpeg;base64,${base64Encode(bytes)}';
      final replyId = _replyingTo?['id'];

      setState(() {
        _isSending = true;
        _replyingTo = null;
      });

      final res = await _apiService.addJournalComment(
        widget.journalId,
        _commentCtrl.text.trim(),
        commentType: 'image',
        imageBase64: b64,
        replyToId: replyId,
      );
      _commentCtrl.clear();
      if (!mounted) return;
      setState(() => _isSending = false);

      if (res is Map && res['success'] == true) {
        setState(() => _comments.add(res['data']));
        widget.onCommentsChanged?.call();
      }
    } catch (_) {
      if (mounted) setState(() => _isSending = false);
    }
  }

  _toggleRecording() async {
    if (_isRecording) {
      _recordTimer?.cancel();
      final path = await _audioRecorder.stop();
      final duration = _recordSeconds;
      setState(() {
        _isRecording = false;
        _recordSeconds = 0;
      });

      if (path != null && duration >= 1) {
        Uint8List bytes;
        if (kIsWeb) {
          bytes = await XFile(path).readAsBytes();
        } else {
          bytes = await File(path).readAsBytes();
        }
        final b64 = 'data:audio/m4a;base64,${base64Encode(bytes)}';
        final replyId = _replyingTo?['id'];

        setState(() {
          _isSending = true;
          _replyingTo = null;
        });

        final res = await _apiService.addJournalComment(
          widget.journalId,
          '',
          commentType: 'audio',
          audioBase64: b64,
          audioDuration: duration,
          replyToId: replyId,
        );
        if (!mounted) return;
        setState(() => _isSending = false);

        if (res is Map && res['success'] == true) {
          setState(() => _comments.add(res['data']));
          widget.onCommentsChanged?.call();
        }
      }
    } else {
      if (await _audioRecorder.hasPermission()) {
        String filePath = '';
        if (!kIsWeb) {
          final dir = await getTemporaryDirectory();
          filePath = '${dir.path}/cmt_${DateTime.now().millisecondsSinceEpoch}.m4a';
        }
        await _audioRecorder.start(
          const RecordConfig(encoder: AudioEncoder.aacLc),
          path: filePath,
        );
        setState(() {
          _isRecording = true;
          _recordSeconds = 0;
        });
        _recordTimer = Timer.periodic(const Duration(seconds: 1), (_) {
          if (mounted) setState(() => _recordSeconds++);
        });
      }
    }
  }

  _sendSticker(String icon) async {
    if (_isSending) return;
    final replyId = _replyingTo?['id'];
    setState(() {
      _isSending = true;
      _replyingTo = null;
    });
    final res = await _apiService.addJournalComment(
      widget.journalId,
      icon,
      commentType: 'sticker',
      replyToId: replyId,
    );
    if (!mounted) return;
    setState(() => _isSending = false);
    if (res is Map && res['success'] == true) {
      setState(() => _comments.add(res['data']));
      widget.onCommentsChanged?.call();
    }
  }

  _sendGif(String url) async {
    if (_isSending || url.trim().isEmpty) return;
    final replyId = _replyingTo?['id'];
    setState(() {
      _isSending = true;
      _replyingTo = null;
    });
    final res = await _apiService.addJournalComment(
      widget.journalId,
      '',
      commentType: 'gif',
      gifUrl: url.trim(),
      replyToId: replyId,
    );
    if (!mounted) return;
    setState(() => _isSending = false);
    if (res is Map && res['success'] == true) {
      setState(() => _comments.add(res['data']));
      widget.onCommentsChanged?.call();
    }
  }

  _togglePlayAudio(int commentId, String rawUrl) async {
    if (_playingCommentId == commentId) {
      await _audioPlayer.stop();
      setState(() => _playingCommentId = null);
    } else {
      await _audioPlayer.stop();
      await _audioPlayer.play(UrlSource(ApiService.resolveImageUrl(rawUrl)));
      setState(() => _playingCommentId = commentId);
    }
  }

  void _showStickerAndGifSheet() {
    int tabIndex = 0;
    final gifSearchCtrl = TextEditingController();
    final customGifCtrl = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1E1B4B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final q = gifSearchCtrl.text.trim().toLowerCase();
          final filteredGifs = q.isEmpty
              ? _presetGifs
              : _presetGifs.where((g) => (g['tag'] ?? '').contains(q)).toList();

          return Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
            child: Container(
              height: MediaQuery.of(ctx).size.height * 0.5,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                children: [
                  Container(
                    height: 38,
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setModalState(() => tabIndex = 0),
                            child: Container(
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: tabIndex == 0 ? const Color(0xFFFBBF24) : Colors.transparent,
                                borderRadius: BorderRadius.circular(9),
                              ),
                              child: Text(
                                'Sticker',
                                style: TextStyle(
                                  color: tabIndex == 0 ? const Color(0xFF0F172A) : Colors.white70,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setModalState(() => tabIndex = 1),
                            child: Container(
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: tabIndex == 1 ? const Color(0xFF38BDF8) : Colors.transparent,
                                borderRadius: BorderRadius.circular(9),
                              ),
                              child: Text(
                                'GIF',
                                style: TextStyle(
                                  color: tabIndex == 1 ? const Color(0xFF0F172A) : Colors.white70,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (tabIndex == 0)
                    Expanded(
                      child: GridView.builder(
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 4,
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                        ),
                        itemCount: _stickerPack.length,
                        itemBuilder: (context, idx) {
                          final item = _stickerPack[idx];
                          return InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () {
                              Navigator.pop(ctx);
                              _sendSticker(item['icon']!);
                            },
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.07),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(item['icon']!, style: const TextStyle(fontSize: 30)),
                                  Text(
                                    item['label']!,
                                    style: const TextStyle(color: Colors.white70, fontSize: 10),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    )
                  else
                    Expanded(
                      child: Column(
                        children: [
                          TextField(
                            controller: gifSearchCtrl,
                            onChanged: (_) => setModalState(() {}),
                            style: const TextStyle(color: Colors.white, fontSize: 13),
                            decoration: InputDecoration(
                              hintText: 'Tìm GIF...',
                              hintStyle: TextStyle(color: Colors.white.withOpacity(0.45)),
                              prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF38BDF8), size: 18),
                              filled: true,
                              fillColor: Colors.white.withOpacity(0.08),
                              contentPadding: const EdgeInsets.symmetric(vertical: 6),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Expanded(
                            child: GridView.builder(
                              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                mainAxisSpacing: 8,
                                crossAxisSpacing: 8,
                                childAspectRatio: 1.5,
                              ),
                              itemCount: filteredGifs.length,
                              itemBuilder: (context, idx) {
                                final url = filteredGifs[idx]['url']!;
                                return GestureDetector(
                                  onTap: () {
                                    Navigator.pop(ctx);
                                    _sendGif(url);
                                  },
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: Image.network(url, fit: BoxFit.cover),
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: customGifCtrl,
                                  style: const TextStyle(color: Colors.white, fontSize: 12),
                                  decoration: InputDecoration(
                                    hintText: 'Hoặc dán URL .gif...',
                                    hintStyle: TextStyle(color: Colors.white.withOpacity(0.45)),
                                    filled: true,
                                    fillColor: Colors.white.withOpacity(0.08),
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(10),
                                      borderSide: BorderSide.none,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              ElevatedButton(
                                onPressed: () {
                                  final link = customGifCtrl.text.trim();
                                  if (link.startsWith('http')) {
                                    Navigator.pop(ctx);
                                    _sendGif(link);
                                  }
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF38BDF8),
                                  foregroundColor: const Color(0xFF0F172A),
                                ),
                                child: const Text('Gửi'),
                              ),
                            ],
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
    );
  }

  void _showCommentActions(Map<String, dynamic> cmt) {
    final bool isMine = cmt['is_mine'] == true;
    final emojis = ['❤️', '👍', '😂', '😮', '😢'];

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1B4B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: emojis.map((e) {
                  return GestureDetector(
                    onTap: () async {
                      Navigator.pop(ctx);
                      final res = await _apiService.reactJournalComment(cmt['id'], e);
                      if (res is Map && res['success'] == true && mounted) {
                        setState(() {
                          final idx = _comments.indexWhere((x) => x['id'] == cmt['id']);
                          if (idx != -1) _comments[idx] = res['data'];
                        });
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Text(e, style: const TextStyle(fontSize: 22)),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              Divider(color: Colors.white.withOpacity(0.15)),
              ListTile(
                leading: const Icon(Icons.reply_rounded, color: Color(0xFF38BDF8)),
                title: const Text('Trả lời bình luận', style: TextStyle(color: Colors.white)),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() {
                    _editingComment = null;
                    _replyingTo = cmt;
                  });
                },
              ),
              if (isMine && (cmt['comment_type'] ?? 'text') == 'text')
                ListTile(
                  leading: const Icon(Icons.edit_rounded, color: Color(0xFFFBBF24)),
                  title: const Text('Chỉnh sửa bình luận', style: TextStyle(color: Colors.white)),
                  onTap: () {
                    Navigator.pop(ctx);
                    setState(() {
                      _replyingTo = null;
                      _editingComment = cmt;
                      _commentCtrl.text = cmt['content'] ?? '';
                    });
                  },
                ),
              if (isMine)
                ListTile(
                  leading: Icon(Icons.delete_outline_rounded, color: Colors.redAccent.shade100),
                  title: Text('Xóa bình luận', style: TextStyle(color: Colors.redAccent.shade100)),
                  onTap: () async {
                    Navigator.pop(ctx);
                    final res = await _apiService.deleteComment(cmt['id']);
                    if (res is Map && res['success'] == true && mounted) {
                      setState(() => _comments.removeWhere((x) => x['id'] == cmt['id']));
                      widget.onCommentsChanged?.call();
                    }
                  },
                ),
            ],
          ),
        ),
      ),
    );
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

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        height: MediaQuery.of(context).size.height * 0.78,
        decoration: BoxDecoration(
          color: const Color(0xFF1E1B4B),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border(
            top: BorderSide(color: Colors.white.withOpacity(0.24), width: 1.5),
          ),
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 10, 6),
              child: Row(
                children: [
                  const Icon(Icons.forum_rounded, color: Color(0xFF38BDF8), size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Bình luận (${_comments.length})',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white70),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            Divider(color: Colors.white.withOpacity(0.14), height: 1),

            // Danh sách bình luận
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(color: Color(0xFF38BDF8)),
                    )
                  : _comments.isEmpty
                      ? Center(
                          child: Text(
                            'Chưa có bình luận nào.\nHãy là người đầu tiên chia sẻ cảm nghĩ!',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 13.5),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                          itemCount: _comments.length,
                          itemBuilder: (context, idx) => _buildCommentItem(_comments[idx]),
                        ),
            ),

            // Thanh trạng thái Đang trả lời / Đang chỉnh sửa
            if (_replyingTo != null || _editingComment != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                color: Colors.black.withOpacity(0.25),
                child: Row(
                  children: [
                    Container(
                      width: 3,
                      height: 28,
                      color: _editingComment != null
                          ? const Color(0xFFFBBF24)
                          : const Color(0xFF38BDF8),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _editingComment != null
                            ? 'Đang chỉnh sửa bình luận...'
                            : 'Đang trả lời ${_replyingTo!['username'] ?? 'thành viên'}',
                        style: TextStyle(
                          color: _editingComment != null
                              ? const Color(0xFFFBBF24)
                              : const Color(0xFF38BDF8),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, color: Colors.white60, size: 18),
                      onPressed: () {
                        setState(() {
                          _replyingTo = null;
                          _editingComment = null;
                        });
                        _commentCtrl.clear();
                      },
                    ),
                  ],
                ),
              ),

            // Thanh nhập bình luận đa phương tiện
            Container(
              padding: const EdgeInsets.fromLTRB(8, 8, 10, 12),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A).withOpacity(0.9),
                border: Border(top: BorderSide(color: Colors.white.withOpacity(0.15))),
              ),
              child: _isRecording
                  ? Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
                          onPressed: () async {
                            _recordTimer?.cancel();
                            await _audioRecorder.stop();
                            setState(() {
                              _isRecording = false;
                              _recordSeconds = 0;
                            });
                          },
                        ),
                        Expanded(
                          child: Text(
                            'Đang ghi âm... 00:${_recordSeconds.toString().padLeft(2, '0')}',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                          ),
                        ),
                        ElevatedButton.icon(
                          onPressed: _toggleRecording,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF34D399),
                            foregroundColor: const Color(0xFF0F172A),
                          ),
                          icon: const Icon(Icons.send_rounded, size: 16),
                          label: const Text('Gửi thoại', style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        IconButton(
                          tooltip: 'Gửi ảnh',
                          onPressed: _isSending ? null : () => _pickAndSendImage(ImageSource.gallery),
                          icon: const Icon(Icons.image_rounded, color: Color(0xFF38BDF8), size: 22),
                        ),
                        IconButton(
                          tooltip: 'Ghi âm bình luận',
                          onPressed: _isSending ? null : _toggleRecording,
                          icon: const Icon(Icons.mic_rounded, color: Color(0xFF34D399), size: 22),
                        ),
                        IconButton(
                          tooltip: 'Sticker & GIF',
                          onPressed: _isSending ? null : _showStickerAndGifSheet,
                          icon: const Icon(Icons.emoji_emotions_rounded, color: Color(0xFFFBBF24), size: 22),
                        ),
                        Expanded(
                          child: TextField(
                            controller: _commentCtrl,
                            style: const TextStyle(color: Colors.white, fontSize: 14),
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) => _submitComment(),
                            decoration: InputDecoration(
                              hintText: 'Viết bình luận...',
                              hintStyle: TextStyle(color: Colors.white.withOpacity(0.45)),
                              filled: true,
                              fillColor: Colors.white.withOpacity(0.08),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(20),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        IconButton(
                          onPressed: _isSending ? null : _submitComment,
                          icon: Container(
                            padding: const EdgeInsets.all(9),
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [Color(0xFF0284C7), Color(0xFF6366F1)],
                              ),
                            ),
                            child: const Icon(Icons.send_rounded, color: Colors.white, size: 17),
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCommentItem(Map<String, dynamic> cmt) {
    final String type = cmt['comment_type'] ?? 'text';
    final String username = cmt['username'] ?? 'Thành viên';
    final String? reaction = cmt['reaction'];
    final Map<String, dynamic>? replyTo = cmt['reply_to'];

    return GestureDetector(
      onLongPress: () => _showCommentActions(cmt),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GestureDetector(
              onTap: () {
                if (cmt['user_id'] != null) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => PublicProfileScreen(
                        userId: cmt['user_id'],
                        initialUsername: username,
                        initialAvatar: cmt['avatar'],
                      ),
                    ),
                  );
                }
              },
              child: CircleAvatar(
                radius: 17,
                backgroundColor: const Color(0xFF0F172A),
                backgroundImage: _getAvatarProvider(cmt['avatar'], username),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: type == 'sticker'
                          ? Colors.transparent
                          : Colors.white.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(16),
                      border: type == 'sticker'
                          ? null
                          : Border.all(color: Colors.white.withOpacity(0.14)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              username,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              cmt['is_edited'] == true
                                  ? '${cmt['created_at'] ?? ''} • đã sửa'
                                  : (cmt['created_at'] ?? ''),
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.5),
                                fontSize: 10.5,
                              ),
                            ),
                          ],
                        ),
                        if (replyTo != null) ...[
                          const SizedBox(height: 5),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.24),
                              borderRadius: BorderRadius.circular(8),
                              border: const Border(
                                left: BorderSide(color: Color(0xFF38BDF8), width: 2),
                              ),
                            ),
                            child: Text(
                              '${replyTo['username']}: ${replyTo['content']}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white70, fontSize: 11.5),
                            ),
                          ),
                        ],
                        const SizedBox(height: 5),
                        if (type == 'sticker')
                          Text(cmt['content'] ?? '😊', style: const TextStyle(fontSize: 48))
                        else if ((type == 'image' || type == 'gif') && cmt['image_url'] != null)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.network(
                              ApiService.resolveImageUrl(cmt['image_url']),
                              width: 190,
                              fit: BoxFit.cover,
                            ),
                          )
                        else if (type == 'audio' && cmt['audio_url'] != null)
                          InkWell(
                            onTap: () => _togglePlayAudio(cmt['id'], cmt['audio_url']),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  _playingCommentId == cmt['id']
                                      ? Icons.pause_circle_filled_rounded
                                      : Icons.play_circle_fill_rounded,
                                  color: const Color(0xFF34D399),
                                  size: 28,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'Bình luận thoại • ${cmt['audio_duration'] ?? 0}s',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          )
                        else
                          Text(
                            cmt['content'] ?? '',
                            style: const TextStyle(color: Colors.white, fontSize: 13.5, height: 1.35),
                          ),
                      ],
                    ),
                  ),
                  if (reaction != null)
                    Positioned(
                      bottom: -8,
                      right: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F172A),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.white.withOpacity(0.25)),
                        ),
                        child: Text(reaction, style: const TextStyle(fontSize: 11.5)),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}