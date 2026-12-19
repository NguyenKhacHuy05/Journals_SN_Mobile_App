import 'dart:convert';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/api_service.dart';

typedef JsonMap = Map<String, dynamic>;

enum JournalMode {
  standard,
  audioOnly,
  imageOnly,
  freeform,
  guided,
  gratitude,
  reflection,
}

class JournalEditorScreen extends StatefulWidget {
  final JsonMap? journal;
  final JsonMap? existingJournal;
  final dynamic initialDate;
  final JournalMode? initialMode;
  final JournalMode? mode;

  const JournalEditorScreen({
    super.key,
    this.journal,
    this.existingJournal,
    this.initialDate,
    this.initialMode,
    this.mode,
  });

  @override
  State<JournalEditorScreen> createState() => _JournalEditorScreenState();
}

class _JournalEditorScreenState extends State<JournalEditorScreen> {
  final _apiService = ApiService();
  final _titleCtrl = TextEditingController();
  final _contentCtrl = TextEditingController();
  final _todoCtrl = TextEditingController();
  final _picker = ImagePicker();

  late String _entryDate;
  String _mood = 'Tích cực';
  String _visibility = 'private';
  List<String> _images = [];
  List<String> _audios = [];
  List<JsonMap> _todos = [];
  bool _isSaving = false;

  final List<String> _moodOptions = const [
    'Tích cực',
    'Năng suất',
    'Bình yên',
    'Biết ơn',
    'Suy tư',
  ];

  final List<JsonMap> _visibilityOptions = const [
    {
      'value': 'private',
      'label': 'Riêng tư',
      'desc': 'Chỉ mình bạn có thể xem trang nhật ký này.',
      'icon': Icons.lock_outline_rounded,
      'color': Colors.white70,
    },
    {
      'value': 'friends',
      'label': 'Bạn bè',
      'desc': 'Chỉ những người cùng theo dõi lẫn nhau với bạn mới thấy.',
      'icon': Icons.people_alt_rounded,
      'color': Color(0xFFFBBF24),
    },
    {
      'value': 'followers',
      'label': 'Người theo dõi',
      'desc': 'Tất cả người đang theo dõi tài khoản của bạn đều xem được.',
      'icon': Icons.person_add_alt_1_rounded,
      'color': Color(0xFF38BDF8),
    },
    {
      'value': 'public',
      'label': 'Công khai',
      'desc': 'Hiển thị với mọi thành viên trên bảng tin cộng đồng.',
      'icon': Icons.public_rounded,
      'color': Color(0xFF34D399),
    },
  ];

  JsonMap? get _targetJournal => widget.journal ?? widget.existingJournal;
  bool get _isEditing => _targetJournal != null;

  String _formatDateValue(dynamic rawDate, String fallback) {
    if (rawDate == null) return fallback;
    if (rawDate is DateTime) {
      return '${rawDate.year.toString().padLeft(4, '0')}-${rawDate.month.toString().padLeft(2, '0')}-${rawDate.day.toString().padLeft(2, '0')}';
    }
    final str = rawDate.toString();
    return str.isNotEmpty ? str : fallback;
  }

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final defaultDate =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    final activeMode = widget.initialMode ?? widget.mode;
    if (activeMode == JournalMode.gratitude) {
      _mood = 'Biết ơn';
    } else if (activeMode == JournalMode.reflection) {
      _mood = 'Suy tư';
    }

    final j = _targetJournal;
    if (j != null) {
      _titleCtrl.text = (j['title'] ?? '').toString();
      _contentCtrl.text = (j['content'] ?? '').toString();
      _entryDate = _formatDateValue(
        j['entry_date'] ?? widget.initialDate,
        defaultDate,
      );
      _mood = _moodOptions.contains(j['mood']) ? j['mood'] : 'Tích cực';

      final rawVis = (j['visibility'] ?? 'private').toString();
      const validVis = ['private', 'friends', 'followers', 'public'];
      _visibility = validVis.contains(rawVis) ? rawVis : 'private';

      if (j['images'] is List) {
        _images = (j['images'] as List).map((e) => e.toString()).toList();
      }
      if (j['audios'] is List) {
        _audios = (j['audios'] as List).map((e) => e.toString()).toList();
      }
      if (j['todos'] is List) {
        _todos =
            (j['todos'] as List).map((e) => JsonMap.from(e as Map)).toList();
      }
    } else {
      _entryDate = _formatDateValue(widget.initialDate, defaultDate);
    }
    if (activeMode == JournalMode.imageOnly && j == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _pickImages());
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _contentCtrl.dispose();
    _todoCtrl.dispose();
    super.dispose();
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

  _pickDate() async {
    DateTime initial = DateTime.now();
    try {
      initial = DateTime.parse(_entryDate);
    } catch (_) {}

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: Color(0xFF34D399),
              onPrimary: Color(0xFF0F172A),
              surface: Color(0xFF1E1B4B),
              onSurface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null && mounted) {
      setState(() {
        _entryDate =
            '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
      });
    }
  }

  _pickImages() async {
    try {
      final List<XFile> pickedFiles = await _picker.pickMultiImage(
        imageQuality: 85,
      );
      if (pickedFiles.isEmpty) return;

      for (final file in pickedFiles) {
        final bytes = await file.readAsBytes();
        final base64Img = 'data:image/png;base64,${base64Encode(bytes)}';
        if (mounted) {
          setState(() => _images.add(base64Img));
        }
      }
    } catch (e) {
      _showSnack('Không thể chọn ảnh: $e', isError: true);
    }
  }

  void _addTodo() {
    final text = _todoCtrl.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _todos.add({'text': text, 'is_done': false});
      _todoCtrl.clear();
    });
  }

  _saveJournal() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      _showSnack('Vui lòng nhập tiêu đề nhật ký', isError: true);
      return;
    }

    setState(() => _isSaving = true);

    final dynamic res;
    if (_isEditing) {
      res = await _apiService.updateJournal(
        journalId: _targetJournal!['id'],
        entryDate: _entryDate,
        title: title,
        content: _contentCtrl.text.trim(),
        mood: _mood,
        visibility: _visibility,
        images: _images,
        audios: _audios,
        todos: _todos,
      );
    } else {
      res = await _apiService.createJournal(
        entryDate: _entryDate,
        title: title,
        content: _contentCtrl.text.trim(),
        mood: _mood,
        visibility: _visibility,
        images: _images,
        audios: _audios,
        todos: _todos,
      );
    }

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (res is Map && res['success'] == true) {
      _showSnack(_isEditing ? 'Đã cập nhật nhật ký' : 'Đã lưu nhật ký');
      Navigator.pop(context, true);
    } else {
      _showSnack(
        (res is Map ? res['message'] : null) ?? 'Không thể lưu nhật ký',
        isError: true,
      );
    }
  }

  JsonMap get _currentVisibilityInfo {
    return _visibilityOptions.firstWhere(
      (opt) => opt['value'] == _visibility,
      orElse: () => _visibilityOptions.first,
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentVis = _currentVisibilityInfo;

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
              // Thanh tiêu đề trên cùng
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 6, 16, 6),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded, color: Colors.white),
                    ),
                    Expanded(
                      child: Text(
                        _isEditing ? 'Chỉnh sửa Nhật ký' : 'Viết Nhật ký mới',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: _isSaving ? null : _saveJournal,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF34D399),
                        foregroundColor: const Color(0xFF0F172A),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: _isSaving
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Color(0xFF0F172A),
                              ),
                            )
                          : const Icon(Icons.check_rounded, size: 19),
                      label: Text(
                        _isSaving ? 'Đang lưu...' : 'Lưu',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),

              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 1. Chọn Ngày & Tâm trạng
                      _buildGlassCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.calendar_today_rounded,
                                  size: 16,
                                  color: Color(0xFF38BDF8),
                                ),
                                const SizedBox(width: 8),
                                const Text(
                                  'Ngày ghi nhật ký:',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 13.5,
                                  ),
                                ),
                                const Spacer(),
                                InkWell(
                                  onTap: _pickDate,
                                  borderRadius: BorderRadius.circular(12),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF38BDF8)
                                          .withOpacity(0.16),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: const Color(0xFF38BDF8)
                                            .withOpacity(0.4),
                                      ),
                                    ),
                                    child: Text(
                                      _entryDate,
                                      style: const TextStyle(
                                        color: Color(0xFF38BDF8),
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            const Text(
                              'Tâm trạng hôm nay',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 13.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: _moodOptions.map((m) {
                                final selected = _mood == m;
                                return ChoiceChip(
                                  label: Text(m),
                                  selected: selected,
                                  onSelected: (_) => setState(() => _mood = m),
                                  selectedColor: const Color(0xFF34D399),
                                  backgroundColor:
                                      Colors.white.withOpacity(0.08),
                                  labelStyle: TextStyle(
                                    color: selected
                                        ? const Color(0xFF0F172A)
                                        : Colors.white,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 12.5,
                                  ),
                                  side: BorderSide(
                                    color: selected
                                        ? const Color(0xFF34D399)
                                        : Colors.white.withOpacity(0.18),
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // 2. Chọn 4 chế độ hiển thị (Riêng tư | Bạn bè | Người theo dõi | Công khai)
                      _buildGlassCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(
                                  Icons.shield_outlined,
                                  size: 17,
                                  color: Color(0xFF34D399),
                                ),
                                SizedBox(width: 8),
                                Text(
                                  'Chế độ hiển thị',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: _visibilityOptions.map((opt) {
                                final String val = opt['value'];
                                final bool isSelected = _visibility == val;
                                final Color activeColor = opt['color'];

                                return ChoiceChip(
                                  avatar: Icon(
                                    opt['icon'],
                                    size: 16,
                                    color: isSelected
                                        ? const Color(0xFF0F172A)
                                        : activeColor,
                                  ),
                                  label: Text(opt['label']),
                                  selected: isSelected,
                                  onSelected: (_) =>
                                      setState(() => _visibility = val),
                                  selectedColor: activeColor,
                                  backgroundColor:
                                      Colors.white.withOpacity(0.08),
                                  labelStyle: TextStyle(
                                    color: isSelected
                                        ? const Color(0xFF0F172A)
                                        : Colors.white,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                  side: BorderSide(
                                    color: isSelected
                                        ? activeColor
                                        : Colors.white.withOpacity(0.18),
                                  ),
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 10),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 9,
                              ),
                              decoration: BoxDecoration(
                                color: (currentVis['color'] as Color)
                                    .withOpacity(0.12),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: (currentVis['color'] as Color)
                                      .withOpacity(0.3),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    currentVis['icon'],
                                    size: 16,
                                    color: currentVis['color'],
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      currentVis['desc'],
                                      style: TextStyle(
                                        color: Colors.white.withOpacity(0.88),
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // 3. Tiêu đề & Nội dung nhật ký
                      _buildGlassCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TextField(
                              controller: _titleCtrl,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                              decoration: InputDecoration(
                                hintText: 'Tiêu đề trang nhật ký...',
                                hintStyle: TextStyle(
                                  color: Colors.white.withOpacity(0.4),
                                ),
                                border: InputBorder.none,
                              ),
                            ),
                            Divider(color: Colors.white.withOpacity(0.14)),
                            TextField(
                              controller: _contentCtrl,
                              maxLines: 7,
                              minLines: 5,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                height: 1.5,
                              ),
                              decoration: InputDecoration(
                                hintText:
                                    'Hôm nay của bạn thế nào? Hãy viết ra những suy nghĩ, kỷ niệm hoặc điều bạn biết ơn...',
                                hintStyle: TextStyle(
                                  color: Colors.white.withOpacity(0.4),
                                  fontSize: 14,
                                ),
                                border: InputBorder.none,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // 4. Hình ảnh đính kèm
                      _buildGlassCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.photo_library_outlined,
                                  size: 18,
                                  color: Color(0xFF38BDF8),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Hình ảnh (${_images.length})',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const Spacer(),
                                TextButton.icon(
                                  onPressed: _pickImages,
                                  icon: const Icon(
                                    Icons.add_photo_alternate_rounded,
                                    size: 18,
                                    color: Color(0xFF34D399),
                                  ),
                                  label: const Text(
                                    'Thêm ảnh',
                                    style: TextStyle(
                                      color: Color(0xFF34D399),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (_images.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              SizedBox(
                                height: 110,
                                child: ListView.builder(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: _images.length,
                                  itemBuilder: (_, idx) {
                                    final raw = _images[idx];
                                    return Stack(
                                      children: [
                                        Container(
                                          width: 110,
                                          height: 110,
                                          margin:
                                              const EdgeInsets.only(right: 10),
                                          decoration: BoxDecoration(
                                            borderRadius:
                                                BorderRadius.circular(14),
                                          ),
                                          clipBehavior: Clip.antiAlias,
                                          child: raw.startsWith('/uploads/') ||
                                                  raw.startsWith('http')
                                              ? Image.network(
                                                  ApiService.resolveImageUrl(
                                                      raw),
                                                  fit: BoxFit.cover,
                                                )
                                              : Image.memory(
                                                  base64Decode(raw.contains(',')
                                                      ? raw.split(',').last
                                                      : raw),
                                                  fit: BoxFit.cover,
                                                ),
                                        ),
                                        Positioned(
                                          top: 4,
                                          right: 14,
                                          child: GestureDetector(
                                            onTap: () => setState(
                                                () => _images.removeAt(idx)),
                                            child: Container(
                                              padding: const EdgeInsets.all(4),
                                              decoration: const BoxDecoration(
                                                color: Colors.black87,
                                                shape: BoxShape.circle,
                                              ),
                                              child: const Icon(
                                                Icons.close_rounded,
                                                size: 14,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // 5. Danh sách việc cần làm / Mục tiêu trong ngày
                      _buildGlassCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(
                                  Icons.checklist_rounded,
                                  size: 18,
                                  color: Color(0xFFFBBF24),
                                ),
                                SizedBox(width: 8),
                                Text(
                                  'Danh sách việc cần làm',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _todoCtrl,
                                    onSubmitted: (_) => _addTodo(),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 14,
                                    ),
                                    decoration: InputDecoration(
                                      hintText:
                                          'Thêm mục tiêu hoặc việc cần làm...',
                                      hintStyle: TextStyle(
                                        color: Colors.white.withOpacity(0.45),
                                        fontSize: 13.5,
                                      ),
                                      filled: true,
                                      fillColor: Colors.white.withOpacity(0.07),
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 10,
                                      ),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(14),
                                        borderSide: BorderSide.none,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                IconButton(
                                  onPressed: _addTodo,
                                  style: IconButton.styleFrom(
                                    backgroundColor: const Color(0xFF38BDF8),
                                    foregroundColor: const Color(0xFF0F172A),
                                  ),
                                  icon: const Icon(Icons.add_rounded),
                                ),
                              ],
                            ),
                            if (_todos.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              ..._todos.asMap().entries.map((entry) {
                                final idx = entry.key;
                                final t = entry.value;
                                final done = t['is_done'] == true;
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 4),
                                  child: Row(
                                    children: [
                                      Checkbox(
                                        value: done,
                                        activeColor: const Color(0xFF34D399),
                                        checkColor: const Color(0xFF0F172A),
                                        onChanged: (val) {
                                          setState(() {
                                            _todos[idx]['is_done'] =
                                                val ?? false;
                                          });
                                        },
                                      ),
                                      Expanded(
                                        child: Text(
                                          t['text'] ?? '',
                                          style: TextStyle(
                                            color: done
                                                ? Colors.white38
                                                : Colors.white,
                                            decoration: done
                                                ? TextDecoration.lineThrough
                                                : null,
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        icon: const Icon(
                                          Icons.delete_outline_rounded,
                                          size: 18,
                                          color: Colors.white54,
                                        ),
                                        onPressed: () => setState(
                                            () => _todos.removeAt(idx)),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                            ],
                          ],
                        ),
                      ),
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

  Widget _buildGlassCard({required Widget child}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.08),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Colors.white.withOpacity(0.18)),
          ),
          child: child,
        ),
      ),
    );
  }
}