import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:html_editor_enhanced/html_editor.dart';
import '../services/api_service.dart';
import '../widgets/glass_text.dart';

class NoteEditorScreen extends StatefulWidget {
  final Map<String, dynamic>? note;

  const NoteEditorScreen({super.key, this.note});

  @override
  State<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends State<NoteEditorScreen> {
  final HtmlEditorController _controller = HtmlEditorController();
  final _titleController = TextEditingController();
  final _apiService = ApiService();

  bool _isSaving = false;
  bool _isToolbarExpanded = true;

  @override
  void initState() {
    super.initState();
    if (widget.note != null) {
      _titleController.text = widget.note!['title'] ?? '';
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              isError ? Icons.error_outline : Icons.check_circle_outline,
              color: Colors.white,
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor:
            isError ? Colors.redAccent.shade700 : Colors.teal.shade600,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  void _saveNote() async {
    final title = _titleController.text.trim();
    final contentHtml = await _controller.getText();

    if (title.isEmpty || contentHtml.isEmpty) {
      _showSnackBar('Vui lòng nhập đầy đủ tiêu đề và nội dung', isError: true);
      return;
    }

    setState(() => _isSaving = true);

    final result = widget.note == null
        ? await _apiService.createNote(title, contentHtml)
        : await _apiService.updateNote(widget.note!['id'], title, contentHtml);

    setState(() => _isSaving = false);
    if (!mounted) return;

    if (result['success'] == true || result['data'] != null) {
      Navigator.pop(context, true);
    } else {
      _showSnackBar(result['message'] ?? 'Thao tác thất bại', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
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
        title: GradientGlassText(
          widget.note == null ? 'Tạo ghi chú mới' : 'Chỉnh sửa ghi chú',
          colors: const [Colors.white, Color(0xFFBAE6FD), Color(0xFF38BDF8)],
          style: const TextStyle(
            fontSize: 18.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.2,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12, top: 8, bottom: 8),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: const LinearGradient(
                  colors: [Color(0xFF0284C7), Color(0xFF6366F1)],
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF38BDF8).withOpacity(0.35),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: ElevatedButton.icon(
                onPressed: _isSaving ? null : _saveNote,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                icon: _isSaving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Icon(Icons.check_rounded,
                        color: Colors.white, size: 18),
                label: const Text(
                  'Lưu',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          // 1. Nền Gradient chuyển sắc sâu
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

          // 2. Ambient Orbs
          Positioned(
            top: -70,
            right: -50,
            child: _buildGlowOrb(220, const Color(0xFF6366F1).withOpacity(0.4)),
          ),
          Positioned(
            bottom: -90,
            left: -60,
            child: _buildGlowOrb(250, const Color(0xFF06B6D4).withOpacity(0.3)),
          ),

          // 3. Khung soạn thảo
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Column(
                children: [
                  // Ô nhập Tiêu đề phong cách kính mờ
                  ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.10),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.22),
                          ),
                        ),
                        child: TextField(
                          controller: _titleController,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Tiêu đề ghi chú...',
                            hintStyle: TextStyle(
                              color: Colors.white.withOpacity(0.45),
                              fontWeight: FontWeight.w500,
                            ),
                            prefixIcon: const Icon(
                              Icons.title_rounded,
                              color: Color(0xFF38BDF8),
                            ),
                            border: InputBorder.none,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Nút Thu gọn / Mở rộng Toolbar phong cách kính
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                      child: InkWell(
                        onTap: () {
                          setState(() {
                            _isToolbarExpanded = !_isToolbarExpanded;
                          });
                        },
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              vertical: 10.0, horizontal: 14.0),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: Colors.white.withOpacity(0.18),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Row(
                                children: [
                                  Icon(
                                    Icons.format_color_fill_outlined,
                                    size: 20,
                                    color: Color(0xFF38BDF8),
                                  ),
                                  SizedBox(width: 8),
                                  Text(
                                    'Công cụ chỉnh sửa',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                              Icon(
                                _isToolbarExpanded
                                    ? Icons.keyboard_arrow_up_rounded
                                    : Icons.keyboard_arrow_down_rounded,
                                color: Colors.white.withOpacity(0.8),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Trình chỉnh sửa HTML đặt trong thẻ sáng bán trong suốt viền phát sáng
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.95),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: const Color(0xFF38BDF8).withOpacity(0.5),
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.25),
                            blurRadius: 20,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: HtmlEditor(
                        controller: _controller,
                        htmlEditorOptions: HtmlEditorOptions(
                          hint: "Nhập nội dung ghi chú ở đây...",
                          initialText: widget.note != null
                              ? (widget.note!['content'] ?? "")
                              : "",
                          autoAdjustHeight: false,
                        ),
                        htmlToolbarOptions: HtmlToolbarOptions(
                          toolbarPosition: ToolbarPosition.aboveEditor,
                          toolbarType: _isToolbarExpanded
                              ? ToolbarType.nativeExpandable
                              : ToolbarType.nativeGrid,
                          defaultToolbarButtons: _isToolbarExpanded
                              ? const [
                                  StyleButtons(),
                                  FontSettingButtons(fontSizeUnit: false),
                                  FontButtons(clearAll: false),
                                  ColorButtons(),
                                  ListButtons(listStyles: false),
                                  ParagraphButtons(
                                    textDirection: false,
                                    lineHeight: false,
                                    caseConverter: false,
                                  ),
                                  InsertButtons(
                                    link: true,
                                    picture: true,
                                    hr: true,
                                  ),
                                ]
                              : [],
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
    );
  }

  Widget _buildGlowOrb(double size, Color color) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [color, color.withOpacity(0)]),
      ),
    );
  }
}