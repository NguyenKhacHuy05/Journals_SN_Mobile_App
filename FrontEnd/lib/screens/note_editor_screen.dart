import 'dart:async';
import 'dart:convert';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api_service.dart';

class NoteEditorScreen extends StatefulWidget {
  final Map<String, dynamic>? note;

  const NoteEditorScreen({super.key, this.note});

  @override
  State<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends State<NoteEditorScreen> {
  final _apiService = ApiService();
  final _titleCtrl = TextEditingController();
  final _contentCtrl = TextEditingController();

  Timer? _draftTimer;
  bool _isSaving = false;
  bool _isPinned = false;
  String _selectedColor = '#38BDF8';
  String _selectedCategory = 'Cá nhân';

  String? _draftSavedAt;
  Map<String, dynamic>? _pendingDraft;

  late String _initialTitle;
  late String _initialContent;
  late bool _initialPinned;
  late String _initialColor;
  late String _initialCategory;

  static const _categories = [
    'Cá nhân',
    'Công việc',
    'Học tập',
    'Ý tưởng',
    'Mua sắm',
    'Khác',
  ];

  static const _colorOptions = [
    {'hex': '#38BDF8', 'name': 'Xanh trời'},
    {'hex': '#34D399', 'name': 'Xanh ngọc'},
    {'hex': '#FBBF24', 'name': 'Vàng'},
    {'hex': '#F472B6', 'name': 'Hồng'},
    {'hex': '#A78BFA', 'name': 'Tím'},
    {'hex': '#FB923C', 'name': 'Cam'},
  ];

  bool get _isEditing => widget.note != null;
  String get _draftKey =>
      _isEditing ? 'note_draft_${widget.note!['id']}' : 'note_draft_new';

  Color get _accentColor => _parseHexColor(_selectedColor);

  bool get _hasChanges =>
      _titleCtrl.text.trim() != _initialTitle.trim() ||
      _contentCtrl.text.trim() != _initialContent.trim() ||
      _isPinned != _initialPinned ||
      _selectedColor != _initialColor ||
      _selectedCategory != _initialCategory;

  int get _wordCount {
    final text = _contentCtrl.text.trim();
    if (text.isEmpty) return 0;
    return text.split(RegExp(r'\s+')).length;
  }

  @override
  void initState() {
    super.initState();
    _initialTitle = (widget.note?['title'] ?? '').toString();
    _initialContent =
        _cleanLegacyHtml((widget.note?['content'] ?? '').toString());
    _initialPinned = widget.note?['is_pinned'] == true;
    _initialColor = (widget.note?['color'] ?? '#38BDF8').toString();
    _initialCategory = (widget.note?['category'] ?? 'Cá nhân').toString();

    if (!_categories.contains(_initialCategory)) {
      _initialCategory = 'Cá nhân';
    }
    if (!_colorOptions.any((c) => c['hex'] == _initialColor)) {
      _initialColor = '#38BDF8';
    }

    _titleCtrl.text = _initialTitle;
    _contentCtrl.text = _initialContent;
    _isPinned = _initialPinned;
    _selectedColor = _initialColor;
    _selectedCategory = _initialCategory;

    _titleCtrl.addListener(_onFieldChanged);
    _contentCtrl.addListener(_onFieldChanged);

    _checkExistingDraft();
  }

  @override
  void dispose() {
    _draftTimer?.cancel();
    _titleCtrl.removeListener(_onFieldChanged);
    _contentCtrl.removeListener(_onFieldChanged);
    _titleCtrl.dispose();
    _contentCtrl.dispose();
    super.dispose();
  }

  Color _parseHexColor(String hex) {
    final clean = hex.replaceFirst('#', '');
    if (clean.length == 6) {
      final value = int.tryParse('FF$clean', radix: 16);
      if (value != null) return Color(value);
    }
    return const Color(0xFF38BDF8);
  }

  String _cleanLegacyHtml(String raw) {
    if (!raw.contains('<') && !raw.contains('>')) return raw;
    return raw
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'</p>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<[^>]*>'), '')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .trim();
  }

  void _onFieldChanged() {
    if (!mounted) return;
    setState(() {});
    _scheduleDraftSave();
  }

  void _scheduleDraftSave() {
    _draftTimer?.cancel();
    _draftTimer = Timer(const Duration(milliseconds: 800), _saveDraft);
  }

  Future<void> _checkExistingDraft() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_draftKey);
      if (raw == null || raw.isEmpty) return;

      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final dTitle = (decoded['title'] ?? '').toString();
      final dContent = (decoded['content'] ?? '').toString();

      final isDifferent = dTitle.trim() != _initialTitle.trim() ||
          dContent.trim() != _initialContent.trim();

      if (isDifferent &&
          (dTitle.isNotEmpty || dContent.isNotEmpty) &&
          mounted) {
        setState(() => _pendingDraft = decoded);
      }
    } catch (_) {}
  }

  Future<void> _saveDraft() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!_hasChanges) {
        await prefs.remove(_draftKey);
        if (mounted) setState(() => _draftSavedAt = null);
        return;
      }

      final now = DateTime.now();
      final hhmm =
          '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

      final payload = {
        'title': _titleCtrl.text,
        'content': _contentCtrl.text,
        'is_pinned': _isPinned,
        'color': _selectedColor,
        'category': _selectedCategory,
        'saved_at': hhmm,
      };
      await prefs.setString(_draftKey, jsonEncode(payload));
      if (mounted) {
        setState(() => _draftSavedAt = hhmm);
      }
    } catch (_) {}
  }

  Future<void> _clearDraft() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_draftKey);
      if (mounted) {
        setState(() {
          _draftSavedAt = null;
          _pendingDraft = null;
        });
      }
    } catch (_) {}
  }

  void _restoreDraft() {
    final d = _pendingDraft;
    if (d == null) return;
    setState(() {
      _titleCtrl.text = (d['title'] ?? '').toString();
      _contentCtrl.text = (d['content'] ?? '').toString();
      _isPinned = d['is_pinned'] == true;
      final c = (d['color'] ?? '#38BDF8').toString();
      if (_colorOptions.any((item) => item['hex'] == c)) _selectedColor = c;
      final cat = (d['category'] ?? 'Cá nhân').toString();
      if (_categories.contains(cat)) _selectedCategory = cat;
      _draftSavedAt = d['saved_at']?.toString();
      _pendingDraft = null;
    });
    _showSnack('Đã khôi phục bản nháp');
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

  Future<bool> _confirmDiscardIfNeeded() async {
    if (!_hasChanges) return true;
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1B4B),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: Colors.white.withOpacity(0.2)),
        ),
        title: const Text(
          'Chưa lưu thay đổi',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Bản nháp đã được tự động lưu trên thiết bị. Bạn muốn thoát chứ?',
          style: TextStyle(color: Colors.white.withOpacity(0.8)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Ở lại', style: TextStyle(color: Colors.white70)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent.shade700,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Thoát'),
          ),
        ],
      ),
    );
    return result == true;
  }

  void _saveNote() async {
    final title = _titleCtrl.text.trim();
    final content = _contentCtrl.text.trim();

    if (title.isEmpty || content.isEmpty) {
      _showSnack('Vui lòng nhập đầy đủ tiêu đề và nội dung', isError: true);
      return;
    }

    setState(() => _isSaving = true);

    final result = !_isEditing
        ? await _apiService.createNote(
            title,
            content,
            isPinned: _isPinned,
            color: _selectedColor,
            category: _selectedCategory,
          )
        : await _apiService.updateNote(
            widget.note!['id'],
            title,
            content,
            isPinned: _isPinned,
            color: _selectedColor,
            category: _selectedCategory,
          );

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (result is Map && (result['success'] == true || result['data'] != null)) {
      await _clearDraft();
      _showSnack(_isEditing ? 'Đã cập nhật ghi chú' : 'Đã lưu ghi chú');
      if (mounted) Navigator.pop(context, true);
    } else {
      _showSnack(
        (result is Map ? result['message'] : null) ?? 'Không thể lưu ghi chú',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final updatedAt = (widget.note?['updated_at'] ??
            widget.note?['created_at'] ??
            '')
        .toString();

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        await _saveDraft();
        final canLeave = await _confirmDiscardIfNeeded();
        if (canLeave && mounted) Navigator.pop(context);
      },
      child: Scaffold(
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
                        onPressed: () async {
                          await _saveDraft();
                          final canLeave = await _confirmDiscardIfNeeded();
                          if (canLeave && mounted) Navigator.pop(context);
                        },
                        icon: const Icon(
                          Icons.close_rounded,
                          color: Colors.white,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          _isEditing ? 'Chỉnh sửa Ghi chú' : 'Tạo Ghi chú mới',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: _isPinned ? 'Bỏ ghim ghi chú' : 'Ghim ghi chú',
                        onPressed: () {
                          setState(() => _isPinned = !_isPinned);
                          _scheduleDraftSave();
                        },
                        icon: Icon(
                          _isPinned
                              ? Icons.push_pin_rounded
                              : Icons.push_pin_outlined,
                          color: _isPinned
                              ? const Color(0xFFFBBF24)
                              : Colors.white70,
                        ),
                      ),
                      const SizedBox(width: 4),
                      ElevatedButton.icon(
                        onPressed: _isSaving ? null : _saveNote,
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
                        // Banner khôi phục bản nháp (nếu có)
                        if (_pendingDraft != null) ...[
                          _buildGlassCard(
                            borderColor:
                                const Color(0xFFFBBF24).withOpacity(0.5),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.restore_rounded,
                                  color: Color(0xFFFBBF24),
                                  size: 20,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Phát hiện bản nháp lưu lúc ${_pendingDraft!['saved_at'] ?? ''}. Bạn muốn khôi phục?',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed: _clearDraft,
                                  child: const Text(
                                    'Bỏ qua',
                                    style: TextStyle(color: Colors.white60),
                                  ),
                                ),
                                ElevatedButton(
                                  onPressed: _restoreDraft,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFFFBBF24),
                                    foregroundColor: const Color(0xFF0F172A),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                  ),
                                  child: const Text(
                                    'Khôi phục',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],

                        // 1. Nhãn phân loại & Màu nhấn
                        _buildGlassCard(
                          borderColor: _accentColor.withOpacity(0.4),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Row(
                                children: [
                                  Icon(
                                    Icons.label_outline_rounded,
                                    size: 17,
                                    color: Color(0xFF38BDF8),
                                  ),
                                  SizedBox(width: 8),
                                  Text(
                                    'Nhãn phân loại',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: _categories.map((cat) {
                                  final selected = _selectedCategory == cat;
                                  return ChoiceChip(
                                    label: Text(cat),
                                    selected: selected,
                                    onSelected: (_) {
                                      setState(() => _selectedCategory = cat);
                                      _scheduleDraftSave();
                                    },
                                    selectedColor: _accentColor,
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
                                          ? _accentColor
                                          : Colors.white.withOpacity(0.18),
                                    ),
                                  );
                                }).toList(),
                              ),
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.palette_outlined,
                                    size: 17,
                                    color: Color(0xFFFBBF24),
                                  ),
                                  const SizedBox(width: 8),
                                  const Text(
                                    'Màu nhấn:',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Wrap(
                                      spacing: 10,
                                      children: _colorOptions.map((item) {
                                        final hex = item['hex']!;
                                        final color = _parseHexColor(hex);
                                        final isSelected =
                                            _selectedColor == hex;
                                        return GestureDetector(
                                          onTap: () {
                                            setState(
                                                () => _selectedColor = hex);
                                            _scheduleDraftSave();
                                          },
                                          child: AnimatedContainer(
                                            duration: const Duration(
                                              milliseconds: 180,
                                            ),
                                            width: 28,
                                            height: 28,
                                            decoration: BoxDecoration(
                                              color: color,
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: isSelected
                                                    ? Colors.white
                                                    : Colors.transparent,
                                                width: 2.5,
                                              ),
                                              boxShadow: isSelected
                                                  ? [
                                                      BoxShadow(
                                                        color: color
                                                            .withOpacity(0.55),
                                                        blurRadius: 10,
                                                      ),
                                                    ]
                                                  : null,
                                            ),
                                            child: isSelected
                                                ? const Icon(
                                                    Icons.check_rounded,
                                                    size: 16,
                                                    color: Color(0xFF0F172A),
                                                  )
                                                : null,
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),

                        // 2. Thanh thông tin & trạng thái nháp
                        _buildGlassCard(
                          child: Row(
                            children: [
                              Icon(
                                _isPinned
                                    ? Icons.push_pin_rounded
                                    : Icons.sticky_note_2_outlined,
                                size: 17,
                                color: _isPinned
                                    ? const Color(0xFFFBBF24)
                                    : _accentColor,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '$_wordCount từ • ${_contentCtrl.text.length} ký tự',
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 13,
                                ),
                              ),
                              const Spacer(),
                              if (_hasChanges)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFBBF24)
                                        .withOpacity(0.16),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: const Color(0xFFFBBF24)
                                          .withOpacity(0.4),
                                    ),
                                  ),
                                  child: Text(
                                    _draftSavedAt != null
                                        ? 'Đã lưu nháp $_draftSavedAt'
                                        : 'Chưa lưu',
                                    style: const TextStyle(
                                      color: Color(0xFFFBBF24),
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                )
                              else if (updatedAt.isNotEmpty)
                                Text(
                                  updatedAt,
                                  style: TextStyle(
                                    color: Colors.white.withOpacity(0.5),
                                    fontSize: 11.5,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),

                        // 3. Thẻ nhập Tiêu đề & Nội dung ghi chú
                        _buildGlassCard(
                          borderColor: _accentColor.withOpacity(0.45),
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
                                  hintText: 'Tiêu đề ghi chú...',
                                  hintStyle: TextStyle(
                                    color: Colors.white.withOpacity(0.4),
                                  ),
                                  suffixIcon: _titleCtrl.text.isNotEmpty
                                      ? IconButton(
                                          tooltip: 'Xóa tiêu đề',
                                          icon: const Icon(
                                            Icons.close_rounded,
                                            size: 18,
                                            color: Colors.white54,
                                          ),
                                          onPressed: () => _titleCtrl.clear(),
                                        )
                                      : null,
                                  border: InputBorder.none,
                                ),
                              ),
                              Divider(color: Colors.white.withOpacity(0.14)),
                              TextField(
                                controller: _contentCtrl,
                                maxLines: null,
                                minLines: 12,
                                keyboardType: TextInputType.multiline,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  height: 1.55,
                                ),
                                decoration: InputDecoration(
                                  hintText:
                                      'Viết nhanh ý tưởng, việc cần nhớ hoặc nội dung ghi chú tại đây...',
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
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGlassCard({required Widget child, Color? borderColor}) {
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
            border: Border.all(
              color: borderColor ?? Colors.white.withOpacity(0.18),
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}