import 'dart:ui';
import 'package:flutter/material.dart';
import '../services/api_service.dart';
import 'journal_editor_screen.dart';
import 'note_editor_screen.dart';
import '../widgets/glass_text.dart';

class CalendarScreen extends StatefulWidget {
  final bool isEmbedded;

  const CalendarScreen({super.key, this.isEmbedded = false});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  final _apiService = ApiService();

  DateTime _focusedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime _selectedDate = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    DateTime.now().day,
  );

  List<dynamic> _allJournals = [];
  List<dynamic> _allNotes = [];
  bool _isLoading = true;
  String _filterType = 'all'; // 'all' | 'journal' | 'note'

  final List<String> _weekDays = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];

  @override
  void initState() {
    super.initState();
    _loadCalendarData();
  }

  Future<void> _loadCalendarData() async {
    setState(() => _isLoading = true);

    final profileRes = await _apiService.getProfile();
    final role = profileRes['data']?['role']?.toString().toLowerCase();

    final journals = await _apiService.getJournals();
    final notes = role == 'admin'
        ? await _apiService.getAllNotesAdmin()
        : await _apiService.getMyNotes();

    if (mounted) {
      setState(() {
        _allJournals = journals is List ? journals : [];
        _allNotes = notes is List ? notes : [];
        _isLoading = false;
      });
    }
  }

  String _toDateKey(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  String _formatDisplayDate(DateTime date) {
    final d = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    return '$d/$m/${date.year}';
  }

  String _extractDateKey(dynamic rawDate) {
    if (rawDate == null) return '';
    final str = rawDate.toString().trim();
    if (str.isEmpty) return '';

    if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(str)) {
      return str;
    }

    final parsedIso = DateTime.tryParse(str);
    if (parsedIso != null) {
      final local = parsedIso.toLocal();
      return _toDateKey(local);
    }

    final rfcMatch =
        RegExp(r'(\d{1,2})\s+([A-Za-z]{3})\s+(\d{4})').firstMatch(str);
    if (rfcMatch != null) {
      const months = {
        'Jan': '01',
        'Feb': '02',
        'Mar': '03',
        'Apr': '04',
        'May': '05',
        'Jun': '06',
        'Jul': '07',
        'Aug': '08',
        'Sep': '09',
        'Oct': '10',
        'Nov': '11',
        'Dec': '12',
      };
      final day = rfcMatch.group(1)!.padLeft(2, '0');
      final month = months[rfcMatch.group(2)!] ?? '01';
      final year = rfcMatch.group(3)!;
      return '$year-$month-$day';
    }

    return '';
  }

  List<dynamic> _journalsForDate(DateTime date) {
    final key = _toDateKey(date);
    return _allJournals.where((j) {
      final entryKey = _extractDateKey(j['entry_date'] ?? j['created_at']);
      return entryKey == key;
    }).toList();
  }

  List<dynamic> _notesForDate(DateTime date) {
    final key = _toDateKey(date);
    return _allNotes.where((n) {
      final noteKey = _extractDateKey(n['created_at'] ?? n['updated_at']);
      return noteKey == key;
    }).toList();
  }

  String _stripHtml(String html) {
    return html
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll('&nbsp;', ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  void _changeMonth(int offset) {
    setState(() {
      _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month + offset);
    });
  }

  void _jumpToToday() {
    final now = DateTime.now();
    setState(() {
      _focusedMonth = DateTime(now.year, now.month);
      _selectedDate = DateTime(now.year, now.month, now.day);
    });
  }

  Future<void> _openJournalEditor([Map<String, dynamic>? journal]) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => JournalEditorScreen(
          journal: journal,
          initialDate: _selectedDate,
        ),
      ),
    );
    if (result == true) {
      _loadCalendarData();
    }
  }

  Future<void> _openNoteEditor([Map<String, dynamic>? note]) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => NoteEditorScreen(note: note),
      ),
    );
    if (result == true) {
      _loadCalendarData();
    }
  }

  @override
  Widget build(BuildContext context) {
    final selectedJournals = _journalsForDate(_selectedDate);
    final selectedNotes = _notesForDate(_selectedDate);

    final showJournals = _filterType == 'all' || _filterType == 'journal';
    final showNotes = _filterType == 'all' || _filterType == 'note';
    final screenWidth = MediaQuery.of(context).size.width;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: !widget.isEmbedded,
        leading: widget.isEmbedded
            ? null
            : IconButton(
                icon: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.15),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white.withOpacity(0.3)),
                  ),
                  child: const Icon(Icons.arrow_back_ios_new,
                      size: 18, color: Colors.white),
                ),
                onPressed: () => Navigator.pop(context),
              ),
        title: const GradientGlassText(
          'Lịch Nhật ký & Ghi chú',
          colors: [Colors.white, Color(0xFFBAE6FD), Color(0xFF38BDF8)],
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.3,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: screenWidth < 160
            ? const []
            : screenWidth < 300
                ? [
                    IconButton(
                      icon: const Icon(Icons.today_rounded,
                          color: Color(0xFF38BDF8)),
                      tooltip: 'Hôm nay',
                      onPressed: _jumpToToday,
                    ),
                  ]
                : [
                    TextButton(
                      onPressed: _jumpToToday,
                      child: Text(
                        'Hôm nay',
                        style: TextStyle(
                          color: const Color(0xFF38BDF8),
                          fontWeight: FontWeight.bold,
                          shadows: [
                            Shadow(
                              color: const Color(0xFF38BDF8).withOpacity(0.45),
                              blurRadius: 10,
                            ),
                          ],
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.refresh_rounded,
                          color: Colors.white),
                      tooltip: 'Làm mới',
                      onPressed: _loadCalendarData,
                    ),
                  ],
      ),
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
          SafeArea(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: Color(0xFF38BDF8)),
                  )
                : RefreshIndicator(
                    onRefresh: _loadCalendarData,
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(
                          16, 8, 16, widget.isEmbedded ? 110 : 32),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // 1. Khung Lịch Tháng (Glass Card)
                          _buildCalendarCard(),
                          const SizedBox(height: 18),

                          // 2. Thanh tiêu đề ngày đang chọn & nút tạo nhanh
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    GradientGlassText(
                                      'Ngày ${_formatDisplayDate(_selectedDate)}',
                                      colors: const [
                                        Colors.white,
                                        Color(0xFFFDE68A),
                                        Color(0xFF38BDF8),
                                      ],
                                      style: const TextStyle(
                                        fontSize: 18.5,
                                        fontWeight: FontWeight.w800,
                                        fontFeatures: [
                                          FontFeature.tabularFigures()
                                        ],
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 6),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 4,
                                      children: [
                                        _buildDayCountBadge(
                                          icon: Icons.auto_stories_rounded,
                                          count: selectedJournals.length,
                                          label: 'nhật ký',
                                          color: const Color(0xFFFBBF24),
                                        ),
                                        _buildDayCountBadge(
                                          icon: Icons.sticky_note_2_rounded,
                                          count: selectedNotes.length,
                                          label: 'ghi chú',
                                          color: const Color(0xFF38BDF8),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              _buildQuickAddChip(
                                label: '+ Nhật ký',
                                color: const Color(0xFFFBBF24),
                                onTap: () => _openJournalEditor(),
                              ),
                              const SizedBox(width: 8),
                              _buildQuickAddChip(
                                label: '+ Ghi chú',
                                color: const Color(0xFF38BDF8),
                                onTap: () => _openNoteEditor(),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // 3. Bộ lọc hiển thị theo ngày
                          Row(
                            children: [
                              _buildFilterTab('Tất cả', 'all'),
                              const SizedBox(width: 8),
                              _buildFilterTab(
                                  'Nhật ký (${selectedJournals.length})',
                                  'journal'),
                              const SizedBox(width: 8),
                              _buildFilterTab(
                                  'Ghi chú (${selectedNotes.length})', 'note'),
                            ],
                          ),
                          const SizedBox(height: 14),

                          // 4. Danh sách dữ liệu của ngày đang chọn
                          if ((showJournals && selectedJournals.isEmpty) &&
                                  (showNotes && selectedNotes.isEmpty) ||
                              (_filterType == 'journal' &&
                                  selectedJournals.isEmpty) ||
                              (_filterType == 'note' && selectedNotes.isEmpty))
                            _buildEmptyDayCard()
                          else ...[
                            if (showJournals)
                              ...selectedJournals
                                  .map((j) => _buildJournalDayItem(j)),
                            if (showNotes)
                              ...selectedNotes.map((n) => _buildNoteDayItem(n)),
                          ],
                        ],
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildCalendarCard() {
    final firstDayOfMonth =
        DateTime(_focusedMonth.year, _focusedMonth.month, 1);
    final daysInMonth =
        DateTime(_focusedMonth.year, _focusedMonth.month + 1, 0).day;
    final leadingEmptyCells = firstDayOfMonth.weekday - 1;
    final totalCells = leadingEmptyCells + daysInMonth;

    final now = DateTime.now();
    final todayKey = _toDateKey(now);
    final selectedKey = _toDateKey(_selectedDate);

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.09),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withOpacity(0.2)),
          ),
          child: Column(
            children: [
              // Điều hướng Tháng / Năm với hiệu ứng chữ chuyển sắc
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    onPressed: () => _changeMonth(-1),
                    icon: const Icon(Icons.chevron_left_rounded,
                        color: Colors.white, size: 28),
                  ),
                  GradientGlassText(
                    'Tháng ${_focusedMonth.month}, ${_focusedMonth.year}',
                    colors: const [
                      Colors.white,
                      Color(0xFFBAE6FD),
                      Color(0xFF38BDF8),
                    ],
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.3,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  IconButton(
                    onPressed: () => _changeMonth(1),
                    icon: const Icon(Icons.chevron_right_rounded,
                        color: Colors.white, size: 28),
                  ),
                ],
              ),

              // Chú thích dấu chấm sự kiện
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _buildLegendDot(
                      const Color(0xFFFBBF24), 'Nhật ký (1–3 chấm)'),
                  const SizedBox(width: 16),
                  _buildLegendDot(
                      const Color(0xFF38BDF8), 'Ghi chú (1–3 chấm)'),
                ],
              ),
              const SizedBox(height: 12),

              // Hàng tên thứ trong tuần (T2 - CN)
              Row(
                children: _weekDays.map((dayLabel) {
                  final isWeekend = dayLabel == 'T7' || dayLabel == 'CN';
                  return Expanded(
                    child: Center(
                      child: Text(
                        dayLabel,
                        style: TextStyle(
                          color: isWeekend
                              ? const Color(0xFF38BDF8)
                              : Colors.white.withOpacity(0.75),
                          fontWeight: FontWeight.bold,
                          fontSize: 12.5,
                          shadows: isWeekend
                              ? [
                                  Shadow(
                                    color: const Color(0xFF38BDF8)
                                        .withOpacity(0.5),
                                    blurRadius: 8,
                                  ),
                                ]
                              : null,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 8),

              // Lưới các ngày trong tháng
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: totalCells,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisSpacing: 6,
                  crossAxisSpacing: 6,
                  childAspectRatio: 0.84,
                ),
                itemBuilder: (context, index) {
                  if (index < leadingEmptyCells) {
                    return const SizedBox.shrink();
                  }

                  final dayNumber = index - leadingEmptyCells + 1;
                  final cellDate = DateTime(
                      _focusedMonth.year, _focusedMonth.month, dayNumber);
                  final cellKey = _toDateKey(cellDate);

                  final isSelected = cellKey == selectedKey;
                  final isToday = cellKey == todayKey;

                  // Đếm số lượng thực tế và giới hạn tối đa 3 chấm mỗi loại
                  final journalCount = _journalsForDate(cellDate).length;
                  final noteCount = _notesForDate(cellDate).length;
                  final journalDots = journalCount > 3 ? 3 : journalCount;
                  final noteDots = noteCount > 3 ? 3 : noteCount;
                  final hasAnyEvent = journalCount > 0 || noteCount > 0;

                  return GestureDetector(
                    onTap: () {
                      setState(() => _selectedDate = cellDate);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      decoration: BoxDecoration(
                        gradient: isSelected
                            ? const LinearGradient(
                                colors: [Color(0xFF0284C7), Color(0xFF6366F1)],
                              )
                            : null,
                        color: isSelected
                            ? null
                            : Colors.white
                                .withOpacity(hasAnyEvent ? 0.08 : 0.04),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isToday
                              ? const Color(0xFFFBBF24)
                              : (isSelected
                                  ? Colors.white.withOpacity(0.65)
                                  : (hasAnyEvent
                                      ? Colors.white.withOpacity(0.22)
                                      : Colors.white.withOpacity(0.08))),
                          width: isToday ? 1.6 : 1,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (isSelected || isToday)
                            GlowingStatText(
                              value: '$dayNumber',
                              glowColor: isToday
                                  ? const Color(0xFFFBBF24)
                                  : const Color(0xFF38BDF8),
                              fontSize: 13.5,
                            )
                          else
                            Text(
                              '$dayNumber',
                              style: TextStyle(
                                color: Colors.white
                                    .withOpacity(hasAnyEvent ? 0.95 : 0.78),
                                fontWeight: hasAnyEvent
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                fontSize: 13.5,
                                fontFeatures: const [
                                  FontFeature.tabularFigures()
                                ],
                              ),
                            ),
                          const SizedBox(height: 3),

                          // Hàng 1: Chấm vàng cho Nhật ký (1 đến 3 chấm)
                          if (journalDots > 0)
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: List.generate(
                                journalDots,
                                (_) => Container(
                                  width: 5,
                                  height: 5,
                                  margin: const EdgeInsets.symmetric(
                                      horizontal: 1.2),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFBBF24),
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFFFBBF24)
                                            .withOpacity(0.85),
                                        blurRadius: 4,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),

                          if (journalDots > 0 && noteDots > 0)
                            const SizedBox(height: 2.5),

                          // Hàng 2: Chấm xanh cho Ghi chú (1 đến 3 chấm)
                          if (noteDots > 0)
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: List.generate(
                                noteDots,
                                (_) => Container(
                                  width: 5,
                                  height: 5,
                                  margin: const EdgeInsets.symmetric(
                                      horizontal: 1.2),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF38BDF8),
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFF38BDF8)
                                            .withOpacity(0.85),
                                        blurRadius: 4,
                                      ),
                                    ],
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
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLegendDot(Color color, String label) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(color: color.withOpacity(0.65), blurRadius: 6),
            ],
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withOpacity(0.8),
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildDayCountBadge({
    required IconData icon,
    required int count,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(count > 0 ? 0.16 : 0.06),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: color.withOpacity(count > 0 ? 0.5 : 0.18),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            '$count $label',
            style: TextStyle(
              color: count > 0 ? Colors.white : Colors.white60,
              fontSize: 12,
              fontWeight: count > 0 ? FontWeight.bold : FontWeight.w500,
              fontFeatures: const [FontFeature.tabularFigures()],
              shadows: count > 0
                  ? [Shadow(color: color.withOpacity(0.6), blurRadius: 8)]
                  : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickAddChip({
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withOpacity(0.18),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.6)),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.bold,
            fontSize: 12,
            shadows: [
              Shadow(color: color.withOpacity(0.4), blurRadius: 8),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilterTab(String label, String value) {
    final isSelected = _filterType == value;
    return GestureDetector(
      onTap: () => setState(() => _filterType = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? const Color(0xFF38BDF8)
              : Colors.white.withOpacity(0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected
                ? const Color(0xFF38BDF8)
                : Colors.white.withOpacity(0.22),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? const Color(0xFF0F172A) : Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 12.5,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyDayCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.06),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.15)),
      ),
      child: Column(
        children: [
          Icon(Icons.event_available_rounded,
              size: 40, color: Colors.white.withOpacity(0.35)),
          const SizedBox(height: 10),
          Text(
            'Không có nhật ký hay ghi chú nào trong ngày này',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withOpacity(0.75),
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildJournalDayItem(Map<String, dynamic> journal) {
    final List<dynamic> todos = journal['todos'] ?? [];
    final List<dynamic> images = journal['images'] ?? [];
    final List<dynamic> audios = journal['audios'] ?? [];
    final doneCount = todos.where((t) => t['is_done'] == true).length;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white.withOpacity(0.09),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
              color: const Color(0xFFFBBF24).withOpacity(0.45), width: 1.2),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => _openJournalEditor(journal),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFBBF24).withOpacity(0.2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        'NHẬT KÝ',
                        style: TextStyle(
                          color: Color(0xFFFBBF24),
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '• ${journal['mood'] ?? 'Tích cực'}',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.78),
                          fontSize: 12,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (images.isNotEmpty) ...[
                      const Icon(Icons.photo_rounded,
                          size: 14, color: Color(0xFF34D399)),
                      const SizedBox(width: 3),
                      Text(
                        '${images.length}',
                        style: const TextStyle(
                          color: Color(0xFF34D399),
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                    if (audios.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      const Icon(Icons.mic_rounded,
                          size: 14, color: Color(0xFFFBBF24)),
                      const SizedBox(width: 3),
                      Text(
                        '${audios.length}',
                        style: const TextStyle(
                          color: Color(0xFFFBBF24),
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  journal['title'] ?? '',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    shadows: [
                      Shadow(
                        color: Colors.black.withOpacity(0.4),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                ),
                if ((journal['content'] ?? '').toString().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    journal['content'],
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.78),
                      fontSize: 13.5,
                    ),
                  ),
                ],
                if (todos.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Việc cần làm: hoàn thành $doneCount/${todos.length}',
                    style: const TextStyle(
                      color: Color(0xFF34D399),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      fontFeatures: [FontFeature.tabularFigures()],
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

  Widget _buildNoteDayItem(Map<String, dynamic> note) {
    final preview = _stripHtml(note['content'] ?? '');

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white.withOpacity(0.09),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
              color: const Color(0xFF38BDF8).withOpacity(0.45), width: 1.2),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => _openNoteEditor(note),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFF38BDF8).withOpacity(0.2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        'GHI CHÚ',
                        style: TextStyle(
                          color: Color(0xFF38BDF8),
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const Spacer(),
                    const Icon(Icons.open_in_new_rounded,
                        size: 15, color: Colors.white54),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  note['title'] ?? 'Không có tiêu đề',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    shadows: [
                      Shadow(
                        color: Colors.black.withOpacity(0.4),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                ),
                if (preview.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    preview,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.78),
                      fontSize: 13.5,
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