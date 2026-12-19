import 'package:flutter/material.dart';
import '../screens/journal_editor_screen.dart';

class JournalSpeedDialFab extends StatefulWidget {
  final DateTime? initialDate;
  final VoidCallback onJournalSaved;

  const JournalSpeedDialFab({
    super.key,
    this.initialDate,
    required this.onJournalSaved,
  });

  @override
  State<JournalSpeedDialFab> createState() => _JournalSpeedDialFabState();
}

class _JournalSpeedDialFabState extends State<JournalSpeedDialFab>
    with SingleTickerProviderStateMixin {
  bool _isOpen = false;
  late final AnimationController _controller;
  late final Animation<double> _expandAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      value: 0.0,
      duration: const Duration(milliseconds: 220),
      vsync: this,
    );
    _expandAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutBack,
      reverseCurve: Curves.easeIn,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toggleMenu() {
    setState(() {
      _isOpen = !_isOpen;
      if (_isOpen) {
        _controller.forward();
      } else {
        _controller.reverse();
      }
    });
  }

  _openEditor(JournalMode mode) async {
    if (_isOpen) {
      _toggleMenu();
    }
    final saved = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => JournalEditorScreen(
          initialDate: widget.initialDate,
          initialMode: mode,
        ),
      ),
    );
    if (saved == true) {
      widget.onJournalSaved();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        // 3. Nút trên cùng: Nhật ký ghi âm nhanh
        _buildSubActionItem(
          stepIndex: 3,
          label: 'Ghi âm nhanh',
          icon: Icons.mic_rounded,
          color: const Color(0xFFFBBF24),
          onTap: () => _openEditor(JournalMode.audioOnly),
        ),
        const SizedBox(height: 10),

        // 2. Nút ở giữa: Nhật ký hình ảnh nhanh
        _buildSubActionItem(
          stepIndex: 2,
          label: 'Chụp / Tải ảnh nhanh',
          icon: Icons.photo_camera_rounded,
          color: const Color(0xFF34D399),
          onTap: () => _openEditor(JournalMode.imageOnly),
        ),
        const SizedBox(height: 10),

        // 1. Nút dưới cùng (ngay trên nút chính): Viết thông thường
        _buildSubActionItem(
          stepIndex: 1,
          label: 'Viết thông thường',
          icon: Icons.edit_note_rounded,
          color: const Color(0xFF38BDF8),
          onTap: () => _openEditor(JournalMode.standard),
        ),
        const SizedBox(height: 14),

        // Nút chính màu cam "Viết nhật ký"
        FloatingActionButton.extended(
          heroTag: 'journal_main_speed_dial_fab',
          onPressed: _toggleMenu,
          backgroundColor:
              _isOpen ? const Color(0xFF334155) : const Color(0xFFF59E0B),
          foregroundColor: Colors.white,
          elevation: 6,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
          icon: AnimatedRotation(
            turns: _isOpen ? 0.125 : 0.0,
            duration: const Duration(milliseconds: 200),
            child: Icon(
              _isOpen ? Icons.add_rounded : Icons.menu_book_rounded,
              size: 22,
            ),
          ),
          label: Text(
            _isOpen ? 'Đóng' : 'Viết nhật ký',
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 15,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSubActionItem({
    required int stepIndex,
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return IgnorePointer(
      ignoring: !_isOpen,
      child: AnimatedBuilder(
        animation: _expandAnimation,
        builder: (context, child) {
          final value = _expandAnimation.value.clamp(0.0, 1.0);
          return Opacity(
            opacity: value,
            child: Transform.translate(
              offset: Offset(0, (1 - value) * (18.0 * stepIndex)),
              child: Transform.scale(
                scale: 0.8 + (0.2 * value),
                alignment: Alignment.centerRight,
                child: child,
              ),
            ),
          );
        },
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Nhãn tiêu đề dạng Glassmorphism bên trái nút tròn
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E1B4B).withOpacity(0.92),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: color.withOpacity(0.6)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Text(
                    label,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 13.5,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),

            // Nút tròn phụ
            FloatingActionButton.small(
              heroTag: 'journal_sub_fab_$stepIndex',
              onPressed: onTap,
              backgroundColor: color,
              foregroundColor: const Color(0xFF0F172A),
              elevation: 4,
              child: Icon(icon, size: 20),
            ),
          ],
        ),
      ),
    );
  }
} 