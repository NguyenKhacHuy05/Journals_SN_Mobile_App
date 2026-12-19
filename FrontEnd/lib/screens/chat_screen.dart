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
import '../widgets/glass_text.dart';
import 'public_profile_screen.dart';

class ChatScreen extends StatefulWidget {
  final int partnerId;
  final String partnerName;
  final dynamic partnerAvatar;

  const ChatScreen({
    super.key,
    required this.partnerId,
    required this.partnerName,
    this.partnerAvatar,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _apiService = ApiService();
  final _msgCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final _imagePicker = ImagePicker();

  // Ghi âm & Phát audio
  final AudioRecorder _audioRecorder = AudioRecorder();
  final AudioPlayer _audioPlayer = AudioPlayer();
  bool _isRecording = false;
  int _recordSeconds = 0;
  Timer? _recordTimer;
  int? _playingMsgId;

  // Trả lời trích dẫn
  // Trả lời & Chỉnh sửa tin nhắn
  Map<String, dynamic>? _replyingTo;
  Map<String, dynamic>? _editingMsg;

  // Bộ Sticker biểu cảm cỡ lớn
  static const _stickerPack = [
    {'icon': '🥳', 'label': 'Chúc mừng'},
    {'icon': '🥰', 'label': 'Yêu thương'},
    {'icon': '🤣', 'label': 'Cười xỉu'},
    {'icon': '😭', 'label': 'Khóc ròng'},
    {'icon': '🥺', 'label': 'Năn nỉ'},
    {'icon': '🔥', 'label': 'Cháy quá'},
    {'icon': '👏', 'label': 'Vỗ tay'},
    {'icon': '💯', 'label': 'Chuẩn 100'},
    {'icon': '😴', 'label': 'Buồn ngủ'},
    {'icon': '🤔', 'label': 'Suy ngẫm'},
    {'icon': '🎉', 'label': 'Tiệc tùng'},
    {'icon': '💪', 'label': 'Cố lên'},
    {'icon': '❤️‍🔥', 'label': 'Nhiệt huyết'},
    {'icon': '✨', 'label': 'Tỏa sáng'},
    {'icon': '🫶', 'label': 'Thả tim'},
    {'icon': '☕', 'label': 'Nghỉ ngơi'},
  ];

  // Bộ GIF phản ứng phổ biến (hỗ trợ tìm kiếm theo từ khóa + dán link GIF tùy ý)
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
      'tag': 'bat ngo shock wow',
      'url': 'https://media.giphy.com/media/5VKbvrjxpVJCM/giphy.gif',
    },
    {
      'tag': 'buon khoc sad cry',
      'url': 'https://media.giphy.com/media/OPU6wzx8JrHna/giphy.gif',
    },
    {
      'tag': 'co len fighting cat meo',
      'url': 'https://media.giphy.com/media/JIX9t2j0ZTN9S/giphy.gif',
    },
  ];
  

  List<dynamic> _messages = [];
  bool _isLoading = true;
  bool _isSending = false;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _loadMessages();
    _pollTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      _loadMessages(silent: true);
    });
    _audioPlayer.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _playingMsgId = null);
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _recordTimer?.cancel();
    _audioRecorder.dispose();
    _audioPlayer.dispose();
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadMessages({bool silent = false}) async {
    if (!silent && mounted) {
      setState(() => _isLoading = true);
    }
    final res = await _apiService.getChatMessages(widget.partnerId);
    if (!mounted) return;

    if (res is Map && res['success'] == true) {
      final List<dynamic> newList = res['data'] ?? [];
      final bool hasNew = newList.length != _messages.length;
      setState(() {
        _messages = newList;
        _isLoading = false;
      });
      if (!silent || hasNew) {
        _scrollToBottom();
      }
    } else if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

Future<void> _sendTextMessage() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty || _isSending) return;

    // 1. Nếu đang ở chế độ chỉnh sửa tin nhắn
    if (_editingMsg != null) {
      final targetId = _editingMsg!['id'];
      setState(() {
        _isSending = true;
        _editingMsg = null;
      });
      _msgCtrl.clear();

      final res = await _apiService.editChatMessage(targetId, text);
      if (!mounted) return;
      setState(() => _isSending = false);

      if (res is Map && res['success'] == true) {
        setState(() {
          final idx = _messages.indexWhere((m) => m['id'] == targetId);
          if (idx != -1) _messages[idx] = res['data'];
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(res['message'] ?? 'Không thể chỉnh sửa tin nhắn')),
        );
      }
      return;
    }

    // 2. Gửi tin nhắn mới bình thường
    final replyId = _replyingTo?['id'];
    setState(() {
      _isSending = true;
      _replyingTo = null;
    });
    _msgCtrl.clear();

    final res = await _apiService.sendChatMessage(
      widget.partnerId,
      text,
      msgType: 'text',
      replyToId: replyId,
    );
    if (!mounted) return;

    setState(() => _isSending = false);
    if (res is Map && res['success'] == true) {
      setState(() => _messages.add(res['data']));
      _scrollToBottom();
    } else {
      _msgCtrl.text = text;
    }
  }

  // Chọn & gửi ảnh
  Future<void> _pickAndSendImage(ImageSource source) async {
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

      final res = await _apiService.sendChatMessage(
        widget.partnerId,
        _msgCtrl.text.trim(),
        msgType: 'image',
        imageBase64: b64,
        replyToId: replyId,
      );
      _msgCtrl.clear();

      if (!mounted) return;
      setState(() => _isSending = false);
      if (res is Map && res['success'] == true) {
        setState(() => _messages.add(res['data']));
        _scrollToBottom();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSending = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Không thể gửi ảnh: $e')),
        );
      }
    }
  }

  void _showImageSourceSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1B4B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_library_rounded, color: Color(0xFF38BDF8)),
                title: const Text('Chọn ảnh từ thư viện', style: TextStyle(color: Colors.white)),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickAndSendImage(ImageSource.gallery);
                },
              ),
              ListTile(
                leading: const Icon(Icons.camera_alt_rounded, color: Color(0xFF34D399)),
                title: const Text('Chụp ảnh mới', style: TextStyle(color: Colors.white)),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickAndSendImage(ImageSource.camera);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Ghi âm tin nhắn thoại
  Future<void> _toggleRecording() async {
    if (_isRecording) {
      // Dừng ghi âm và gửi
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
          final response = await Uri.parse(path).resolve('').toString();
          bytes = await XFile(response).readAsBytes();
        } else {
          bytes = await File(path).readAsBytes();
        }
        final b64 = 'data:audio/m4a;base64,${base64Encode(bytes)}';
        final replyId = _replyingTo?['id'];

        setState(() {
          _isSending = true;
          _replyingTo = null;
        });

        final res = await _apiService.sendChatMessage(
          widget.partnerId,
          '',
          msgType: 'audio',
          audioBase64: b64,
          audioDuration: duration,
          replyToId: replyId,
        );
        if (!mounted) return;
        setState(() => _isSending = false);
        if (res is Map && res['success'] == true) {
          setState(() => _messages.add(res['data']));
          _scrollToBottom();
        }
      }
    } else {
      // Bắt đầu ghi âm
      if (await _audioRecorder.hasPermission()) {
        String filePath = '';
        if (!kIsWeb) {
          final dir = await getTemporaryDirectory();
          filePath = '${dir.path}/voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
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

  Future<void> _cancelRecording() async {
    _recordTimer?.cancel();
    await _audioRecorder.stop();
    setState(() {
      _isRecording = false;
      _recordSeconds = 0;
    });
  }

  Future<void> _togglePlayAudio(int msgId, String rawUrl) async {
    if (_playingMsgId == msgId) {
      await _audioPlayer.stop();
      setState(() => _playingMsgId = null);
    } else {
      final fullUrl = ApiService.resolveImageUrl(rawUrl);
      await _audioPlayer.stop();
      await _audioPlayer.play(UrlSource(fullUrl));
      setState(() => _playingMsgId = msgId);
    }
  }

  // Menu nhấn giữ tin nhắn: Thả cảm xúc, Trả lời, Thu hồi
  void _showMessageOptions(Map<String, dynamic> msg) {
    if (msg['is_recalled'] == true) return;
    final bool isMine = msg['is_mine'] == true;
    final emojis = ['❤️', '👍', '😂', '😮', '😢'];

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1B4B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Hàng thả biểu cảm nhanh
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: emojis.map((e) {
                  return GestureDetector(
                    onTap: () async {
                      Navigator.pop(ctx);
                      final res = await _apiService.reactChatMessage(msg['id'], e);
                      if (res is Map && res['success'] == true && mounted) {
                        setState(() {
                          final idx = _messages.indexWhere((m) => m['id'] == msg['id']);
                          if (idx != -1) _messages[idx] = res['data'];
                        });
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Text(e, style: const TextStyle(fontSize: 24)),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              Divider(color: Colors.white.withOpacity(0.15)),
              ListTile(
                leading: const Icon(Icons.reply_rounded, color: Color(0xFF38BDF8)),
                title: const Text('Trả lời tin nhắn', style: TextStyle(color: Colors.white)),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() => _replyingTo = msg);
                },
              ),
              if (isMine && msg['msg_type'] == 'text')
                ListTile(
                  leading: const Icon(Icons.edit_rounded, color: Color(0xFFFBBF24)),
                  title: const Text('Chỉnh sửa tin nhắn', style: TextStyle(color: Colors.white)),
                  onTap: () {
                    Navigator.pop(ctx);
                    setState(() {
                      _replyingTo = null;
                      _editingMsg = msg;
                      _msgCtrl.text = msg['content'] ?? '';
                    });
                  },
                ),
              if (isMine)
                ListTile(
                  leading: Icon(Icons.undo_rounded, color: Colors.redAccent.shade100),
                  title: Text(
                    'Thu hồi tin nhắn',
                    style: TextStyle(color: Colors.redAccent.shade100),
                  ),
                  onTap: () async {
                    Navigator.pop(ctx);
                    final res = await _apiService.recallChatMessage(msg['id']);
                    if (res is Map && res['success'] == true && mounted) {
                      setState(() {
                        final idx = _messages.indexWhere((m) => m['id'] == msg['id']);
                        if (idx != -1) _messages[idx] = res['data'];
                      });
                    }
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _openFullImage(String imageUrl) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            iconTheme: const IconThemeData(color: Colors.white),
          ),
          body: Center(
            child: InteractiveViewer(
              child: Image.network(ApiService.resolveImageUrl(imageUrl)),
            ),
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
    // Tìm index tin nhắn cuối cùng do mình gửi để hiển thị "Đã xem" / "Đã gửi"
    int lastMyMsgIndex = -1;
    for (int i = _messages.length - 1; i >= 0; i--) {
      if (_messages[i]['is_mine'] == true) {
        lastMyMsgIndex = i;
        break;
      }
    }

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F172A).withOpacity(0.75),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 19),
          onPressed: () => Navigator.pop(context),
        ),
        titleSpacing: 0,
        title: GestureDetector(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => PublicProfileScreen(
                  userId: widget.partnerId,
                  initialUsername: widget.partnerName,
                  initialAvatar: widget.partnerAvatar,
                ),
              ),
            );
          },
          child: Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: const Color(0xFF0F172A),
                backgroundImage: _getAvatarProvider(widget.partnerAvatar, widget.partnerName),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    GradientGlassText(
                      widget.partnerName,
                      colors: const [Colors.white, Color(0xFFBAE6FD)],
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      'Nhấn để xem hồ sơ',
                      style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF0F172A), Color(0xFF1E1B4B), Color(0xFF312E81)],
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: _isLoading
                      ? const Center(
                          child: CircularProgressIndicator(color: Color(0xFF38BDF8)),
                        )
                      : ListView.builder(
                          controller: _scrollCtrl,
                          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                          itemCount: _messages.length,
                          itemBuilder: (context, idx) {
                            final m = _messages[idx];
                            final bool isMine = m['is_mine'] == true;
                            final bool isLastMine = idx == lastMyMsgIndex;
                            return _buildMessageBubble(m, isMine, isLastMine);
                          },
                        ),
                ),

                // Thanh xem trước tin nhắn đang trả lời trích dẫn
                if (_replyingTo != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    color: const Color(0xFF1E1B4B),
                    child: Row(
                      children: [
                        Container(
                          width: 3,
                          height: 32,
                          color: const Color(0xFF38BDF8),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _replyingTo!['is_mine'] == true
                                    ? 'Đang trả lời chính mình'
                                    : 'Đang trả lời ${widget.partnerName}',
                                style: const TextStyle(
                                  color: Color(0xFF38BDF8),
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                _replyingTo!['msg_type'] == 'image'
                                    ? '[Hình ảnh]'
                                    : (_replyingTo!['msg_type'] == 'audio'
                                        ? '[Tin nhắn thoại]'
                                        : (_replyingTo!['content'] ?? '')),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.white70, fontSize: 12.5),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, color: Colors.white60, size: 18),
                          onPressed: () => setState(() => _replyingTo = null),
                        ),
                      ],
                    ),
                  ),
                if (_editingMsg != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    color: const Color(0xFF1E1B4B),
                    child: Row(
                      children: [
                        Container(width: 3, height: 32, color: const Color(0xFFFBBF24)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Đang chỉnh sửa tin nhắn',
                                style: TextStyle(
                                  color: Color(0xFFFBBF24),
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                _editingMsg!['content'] ?? '',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.white70, fontSize: 12.5),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, color: Colors.white60, size: 18),
                          onPressed: () {
                            setState(() => _editingMsg = null);
                            _msgCtrl.clear();
                          },
                        ),
                      ],
                    ),
                  ),

                // Thanh nhập liệu (Hỗ trợ Ảnh, Ghi âm & Văn bản)
                _buildInputBar(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputBar() {
    return ClipRRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
          decoration: BoxDecoration(
            color: const Color(0xFF0F172A).withOpacity(0.88),
            border: Border(top: BorderSide(color: Colors.white.withOpacity(0.16))),
          ),
          child: _isRecording
              ? Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
                      onPressed: _cancelRecording,
                    ),
                    const Icon(Icons.fiber_manual_record, color: Colors.redAccent, size: 14),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Đang ghi âm... 00:${_recordSeconds.toString().padLeft(2, '0')}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: _toggleRecording,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF34D399),
                        foregroundColor: const Color(0xFF0F172A),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      icon: const Icon(Icons.send_rounded, size: 16),
                      label: const Text('Gửi thoại', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ],
                )
              : Row(
                  children: [
                    // Nút gửi ảnh
                    IconButton(
                      tooltip: 'Gửi hình ảnh',
                      onPressed: _isSending ? null : _showImageSourceSheet,
                      icon: const Icon(Icons.image_rounded, color: Color(0xFF38BDF8), size: 24),
                    ),
                    // Nút ghi âm
                    IconButton(
                      tooltip: 'Ghi âm tin nhắn thoại',
                      onPressed: _isSending ? null : _toggleRecording,
                      icon: const Icon(Icons.mic_rounded, color: Color(0xFF34D399), size: 24),
                    ),
                    IconButton(
                      tooltip: 'Sticker & GIF',
                      onPressed: _isSending ? null : _showStickerAndGifSheet,
                      icon: const Icon(Icons.emoji_emotions_rounded, color: Color(0xFFFBBF24), size: 24),
                    ),
                    Expanded(
                      child: TextField(
                        controller: _msgCtrl,
                        style: const TextStyle(color: Colors.white, fontSize: 14.5),
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _sendTextMessage(),
                        minLines: 1,
                        maxLines: 4,
                        decoration: InputDecoration(
                          hintText: 'Nhập tin nhắn...',
                          hintStyle: TextStyle(color: Colors.white.withOpacity(0.45)),
                          filled: true,
                          fillColor: Colors.white.withOpacity(0.08),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(22),
                            borderSide: BorderSide(color: Colors.white.withOpacity(0.18)),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(22),
                            borderSide: const BorderSide(color: Color(0xFF38BDF8), width: 1.5),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: _sendTextMessage,
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [Color(0xFF0284C7), Color(0xFF6366F1)],
                          ),
                        ),
                        child: _isSending
                            ? const Padding(
                                padding: EdgeInsets.all(12),
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : const Icon(Icons.send_rounded, color: Colors.white, size: 19),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildMessageBubble(Map<String, dynamic> msg, bool isMine, bool isLastMine) {
    final String msgType = msg['msg_type'] ?? 'text';
    final bool isRecalled = msg['is_recalled'] == true || msgType == 'recalled';
    final String? reaction = msg['reaction'];
    final Map<String, dynamic>? replyTo = msg['reply_to'];
    final bool isRead = msg['is_read'] == true;
    final String? readAt = msg['read_at'];

    return GestureDetector(
      onLongPress: () => _showMessageOptions(msg),
      child: Column(
        crossAxisAlignment: isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.of(context).size.width * 0.75,
                ),
                margin: EdgeInsets.only(bottom: reaction != null ? 14 : 6),
                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
                decoration: BoxDecoration(
                  gradient: (isMine && !isRecalled)
                      ? const LinearGradient(colors: [Color(0xFF0284C7), Color(0xFF4F46E5)])
                      : null,
                  color: isRecalled
                      ? Colors.white.withOpacity(0.05)
                      : (isMine ? null : Colors.white.withOpacity(0.11)),
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(18),
                    topRight: const Radius.circular(18),
                    bottomLeft: Radius.circular(isMine ? 18 : 4),
                    bottomRight: Radius.circular(isMine ? 4 : 18),
                  ),
                  border: (isMine && !isRecalled)
                      ? null
                      : Border.all(color: Colors.white.withOpacity(0.18)),
                ),
                child: Column(
                  crossAxisAlignment:
                      isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                  children: [
                    // Trích dẫn tin nhắn được trả lời
                    if (replyTo != null && !isRecalled) ...[
                      Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.25),
                          borderRadius: BorderRadius.circular(8),
                          border: const Border(
                            left: BorderSide(color: Color(0xFF38BDF8), width: 2.5),
                          ),
                        ),
                        child: Text(
                          replyTo['content'] ?? '',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.75),
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],

                    // Nội dung theo từng loại tin nhắn
                    if (isRecalled)
                      Text(
                        'Tin nhắn đã bị thu hồi',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.45),
                          fontStyle: FontStyle.italic,
                          fontSize: 13.5,
                        ),
                      )
                    else if (msgType == 'image' && msg['image_url'] != null) ...[
                      GestureDetector(
                        onTap: () => _openFullImage(msg['image_url']),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.network(
                            ApiService.resolveImageUrl(msg['image_url']),
                            width: 210,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                      if ((msg['content'] ?? '').toString().isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          msg['content'],
                          style: const TextStyle(color: Colors.white, fontSize: 14),
                        ),
                      ],
                    ] else if (msgType == 'audio' && msg['audio_url'] != null) ...[
                      InkWell(
                        onTap: () => _togglePlayAudio(msg['id'], msg['audio_url']),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _playingMsgId == msg['id']
                                  ? Icons.pause_circle_filled_rounded
                                  : Icons.play_circle_fill_rounded,
                              color: Colors.white,
                              size: 32,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Tin nhắn thoại • ${msg['audio_duration'] ?? 0}s',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 13.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ]
                    else if (msgType == 'sticker')
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        child: Text(
                          msg['content'] ?? '😊',
                          style: const TextStyle(fontSize: 54, height: 1.1),
                        ),
                      )
                    else if (msgType == 'gif' && msg['image_url'] != null)
                      GestureDetector(
                        onTap: () => _openFullImage(msg['image_url']),
                        child: Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: Image.network(
                                ApiService.resolveImageUrl(msg['image_url']),
                                width: 200,
                                fit: BoxFit.cover,
                              ),
                            ),
                            Positioned(
                              left: 8,
                              bottom: 8,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.black.withOpacity(0.65),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Text(
                                  'GIF',
                                  style: TextStyle(
                                    color: Color(0xFF38BDF8),
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ) else
                      Text(
                        msg['content'] ?? '',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14.5,
                          height: 1.38,
                        ),
                      ),
                    
                    const SizedBox(height: 4),
                    Text(
                      msg['created_at'] ?? '',
                      style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 10.5),
                    ),
                  ],
                ),
              ),

              // Huy hiệu cảm xúc (Reaction) góc dưới bong bóng chat
              if (reaction != null && !isRecalled)
                Positioned(
                  bottom: 2,
                  right: isMine ? 8 : null,
                  left: isMine ? null : 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E1B4B),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white.withOpacity(0.25)),
                    ),
                    child: Text(reaction, style: const TextStyle(fontSize: 12)),
                  ),
                ),
            ],
          ),

          // Trạng thái Đã xem / Đã gửi cho tin nhắn cuối cùng của bạn
          if (isMine && isLastMine)
            Padding(
              padding: const EdgeInsets.only(bottom: 8, right: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isRead ? Icons.done_all_rounded : Icons.check_rounded,
                    size: 14,
                    color: isRead ? const Color(0xFF34D399) : Colors.white54,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    isRead
                        ? (readAt != null ? 'Đã xem lúc $readAt' : 'Đã xem')
                        : 'Đã gửi',
                    style: TextStyle(
                      color: isRead ? const Color(0xFF34D399) : Colors.white54,
                      fontSize: 11,
                      fontWeight: isRead ? FontWeight.w600 : FontWeight.normal,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
  Future<void> _sendSticker(String icon, String label) async {
    if (_isSending) return;
    final replyId = _replyingTo?['id'];
    setState(() {
      _isSending = true;
      _replyingTo = null;
    });

    final res = await _apiService.sendChatMessage(
      widget.partnerId,
      icon,
      msgType: 'sticker',
      replyToId: replyId,
    );
    if (!mounted) return;
    setState(() => _isSending = false);
    if (res is Map && res['success'] == true) {
      setState(() => _messages.add(res['data']));
      _scrollToBottom();
    }
  }

  Future<void> _sendGif(String url) async {
    if (_isSending || url.trim().isEmpty) return;
    final replyId = _replyingTo?['id'];
    setState(() {
      _isSending = true;
      _replyingTo = null;
    });

    final res = await _apiService.sendChatMessage(
      widget.partnerId,
      '',
      msgType: 'gif',
      gifUrl: url.trim(),
      replyToId: replyId,
    );
    if (!mounted) return;
    setState(() => _isSending = false);
    if (res is Map && res['success'] == true) {
      setState(() => _messages.add(res['data']));
      _scrollToBottom();
    }
  }

  void _showStickerAndGifSheet() {
    int tabIndex = 0; // 0: Sticker, 1: GIF
    final gifSearchCtrl = TextEditingController();
    final customGifUrlCtrl = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1E1B4B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final query = gifSearchCtrl.text.trim().toLowerCase();
          final filteredGifs = query.isEmpty
              ? _presetGifs
              : _presetGifs
                  .where((g) => (g['tag'] ?? '').contains(query))
                  .toList();

          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(ctx).viewInsets.bottom,
            ),
            child: Container(
              height: MediaQuery.of(ctx).size.height * 0.56,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                border: Border(
                  top: BorderSide(color: Colors.white.withOpacity(0.22), width: 1.5),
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
                  const SizedBox(height: 12),
                  // Thanh chuyển tab Sticker / GIF
                  Container(
                    height: 40,
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setModalState(() => tabIndex = 0),
                            child: Container(
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: tabIndex == 0
                                    ? const Color(0xFFFBBF24)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                'Sticker biểu cảm',
                                style: TextStyle(
                                  color: tabIndex == 0
                                      ? const Color(0xFF0F172A)
                                      : Colors.white70,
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
                                color: tabIndex == 1
                                    ? const Color(0xFF38BDF8)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                'Ảnh động GIF',
                                style: TextStyle(
                                  color: tabIndex == 1
                                      ? const Color(0xFF0F172A)
                                      : Colors.white70,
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
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                          childAspectRatio: 0.92,
                        ),
                        itemCount: _stickerPack.length,
                        itemBuilder: (context, idx) {
                          final item = _stickerPack[idx];
                          final icon = item['icon'] == '咖啡' ? '☕' : item['icon']!;
                          final label = item['label']!;
                          return InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () {
                              Navigator.pop(ctx);
                              _sendSticker(icon, label);
                            },
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.07),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: Colors.white.withOpacity(0.14),
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(icon, style: const TextStyle(fontSize: 34)),
                                  const SizedBox(height: 4),
                                  Text(
                                    label,
                                    style: TextStyle(
                                      color: Colors.white.withOpacity(0.75),
                                      fontSize: 10.5,
                                    ),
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
                            style: const TextStyle(color: Colors.white, fontSize: 13.5),
                            decoration: InputDecoration(
                              hintText: 'Tìm GIF (vd: xin chao, cam on, cuoi, ok...)',
                              hintStyle: TextStyle(color: Colors.white.withOpacity(0.45)),
                              prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF38BDF8), size: 19),
                              filled: true,
                              fillColor: Colors.white.withOpacity(0.08),
                              contentPadding: const EdgeInsets.symmetric(vertical: 8),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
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
                                childAspectRatio: 1.45,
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
                                    borderRadius: BorderRadius.circular(14),
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        Image.network(url, fit: BoxFit.cover),
                                        Positioned(
                                          right: 6,
                                          bottom: 6,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: Colors.black.withOpacity(0.65),
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: const Text(
                                              'GIF',
                                              style: TextStyle(
                                                color: Color(0xFF38BDF8),
                                                fontSize: 10,
                                                fontWeight: FontWeight.bold,
                                              ),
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
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: customGifUrlCtrl,
                                  style: const TextStyle(color: Colors.white, fontSize: 12.5),
                                  decoration: InputDecoration(
                                    hintText: 'Hoặc dán URL ảnh động (.gif)...',
                                    hintStyle: TextStyle(color: Colors.white.withOpacity(0.45)),
                                    filled: true,
                                    fillColor: Colors.white.withOpacity(0.08),
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: BorderSide.none,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              ElevatedButton(
                                onPressed: () {
                                  final link = customGifUrlCtrl.text.trim();
                                  if (link.startsWith('http')) {
                                    Navigator.pop(ctx);
                                    _sendGif(link);
                                  }
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF38BDF8),
                                  foregroundColor: const Color(0xFF0F172A),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                child: const Text('Gửi', style: TextStyle(fontWeight: FontWeight.bold)),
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
}