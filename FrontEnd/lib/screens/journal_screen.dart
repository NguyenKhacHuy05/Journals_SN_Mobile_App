import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import '../services/api_service.dart';
import 'journal_editor_screen.dart';
import '../widgets/journal_speed_dial_fab.dart';


class JournalScreen extends StatefulWidget {
  const JournalScreen({super.key});

  @override
  State<JournalScreen> createState() => _JournalScreenState();
}

class _JournalScreenState extends State<JournalScreen> {
  final _apiService = ApiService();
  List<dynamic> _journals = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadJournals();
  }

  Future<void> _loadJournals() async {
    setState(() => _isLoading = true);
    _journals = await _apiService.getJournals();
    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor:
              isError ? Colors.redAccent.shade700 : Colors.teal.shade600,
          behavior: SnackBarBehavior.fixed,
        ),
      );
  }

  void _openEditor([Map<String, dynamic>? journal]) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => JournalEditorScreen(journal: journal),
      ),
    );
    if (result == true) {
      _loadJournals();
    }
  }

  // Tích chọn nhanh việc cần làm trực tiếp trên thẻ Nhật ký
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
        title: const Text('Xóa nhật ký',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        content: Text('Bạn có chắc muốn xóa trang nhật ký này?',
            style: TextStyle(color: Colors.white.withOpacity(0.8))),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Hủy', style: TextStyle(color: Colors.white70)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent.shade700),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Xóa', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      final res = await _apiService.deleteJournal(journalId);
      _showSnackBar(res['message'] ?? 'Đã xóa', isError: res['success'] != true);
      if (res['success'] == true) {
        _loadJournals();
      }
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
        title: const Text(
          'Nhật ký hoạt động',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          overflow: TextOverflow.ellipsis,
        ),
      ),
      floatingActionButton: JournalSpeedDialFab(
        onJournalSaved: () {
          _loadJournals(); // Thay bằng tên hàm tải lại danh sách nhật ký trong journal_screen.dart
        },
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
                    child: CircularProgressIndicator(color: Color(0xFF38BDF8)))
                : RefreshIndicator(
                    onRefresh: _loadJournals,
                    child: _journals.isEmpty
                        ? ListView(
                            padding: const EdgeInsets.all(24),
                            children: [
                              const SizedBox(height: 60),
                              Icon(Icons.auto_stories_outlined,
                                  size: 68,
                                  color: Colors.white.withOpacity(0.35)),
                              const SizedBox(height: 16),
                              Text(
                                'Chưa có trang nhật ký nào.\nHãy ghi lại hoạt động và danh sách việc cần làm hôm nay!',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.75),
                                  fontSize: 15,
                                  height: 1.5,
                                ),
                              ),
                            ],
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                            itemCount: _journals.length,
                            itemBuilder: (context, index) {
                              final j = _journals[index];
                              final List<dynamic> images = j['images'] ?? [];
                              final List<dynamic> todos = j['todos'] ?? [];
                              final doneCount = todos
                                  .where((t) => t['is_done'] == true)
                                  .length;

                              return Padding(
                                padding: const EdgeInsets.only(bottom: 16),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(22),
                                  child: BackdropFilter(
                                    filter: ImageFilter.blur(
                                        sigmaX: 12, sigmaY: 12),
                                    child: Material(
                                      color: Colors.white.withOpacity(0.09),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(22),
                                        side: BorderSide(
                                            color:
                                                Colors.white.withOpacity(0.2)),
                                      ),
                                      child: InkWell(
                                        onTap: () => _openEditor(j),
                                        child: Padding(
                                          padding: const EdgeInsets.all(16),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              // Hàng Ngày + Mood + Nút Xóa
                                              Row(
                                                children: [
                                                  Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                        horizontal: 10,
                                                        vertical: 4),
                                                    decoration: BoxDecoration(
                                                      color: const Color(
                                                              0xFF38BDF8)
                                                          .withOpacity(0.2),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              10),
                                                    ),
                                                    child: Text(
                                                      j['entry_date'] ?? '',
                                                      style: const TextStyle(
                                                        color:
                                                            Color(0xFF38BDF8),
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        fontSize: 12,
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Expanded(
                                                    child: Text(
                                                      '• ${j['mood'] ?? 'Tích cực'}',
                                                      style: TextStyle(
                                                        color: Colors.white
                                                            .withOpacity(0.75),
                                                        fontSize: 12.5,
                                                      ),
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                                  IconButton(
                                                    icon: Icon(
                                                      Icons
                                                          .delete_outline_rounded,
                                                      color: Colors
                                                          .redAccent.shade100,
                                                      size: 20,
                                                    ),
                                                    padding: EdgeInsets.zero,
                                                    constraints:
                                                        const BoxConstraints(),
                                                    onPressed: () =>
                                                        _deleteJournal(j['id']),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 10),

                                              // Tiêu đề & Nội dung
                                              Text(
                                                j['title'] ?? '',
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 17,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                              if ((j['content'] ?? '')
                                                  .toString()
                                                  .isNotEmpty) ...[
                                                const SizedBox(height: 6),
                                                Text(
                                                  j['content'],
                                                  maxLines: 3,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    color: Colors.white
                                                        .withOpacity(0.8),
                                                    fontSize: 14,
                                                    height: 1.4,
                                                  ),
                                                ),
                                              ],

                                              // Dải hình ảnh hoạt động
                                              if (images.isNotEmpty) ...[
                                                const SizedBox(height: 12),
                                                SizedBox(
                                                  height: 82,
                                                  child: ListView.builder(
                                                    scrollDirection:
                                                        Axis.horizontal,
                                                    itemCount: images.length,
                                                    itemBuilder:
                                                        (context, imgIdx) {
                                                      final raw = images[imgIdx]
                                                          .toString();
                                                      final b64 =
                                                          raw.contains(',')
                                                              ? raw
                                                                  .split(',')
                                                                  .last
                                                              : raw;
                                                      return Container(
                                                        width: 82,
                                                        height: 82,
                                                        margin:
                                                            const EdgeInsets
                                                                .only(
                                                                right: 8),
                                                        decoration:
                                                            BoxDecoration(
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(12),
                                                        ),
                                                        clipBehavior:
                                                            Clip.antiAlias,
                                                        child: Image.memory(
                                                          base64Decode(b64),
                                                          fit: BoxFit.cover,
                                                        ),
                                                      );
                                                    },
                                                  ),
                                                ),
                                              ],

                                              // Danh sách việc cần làm tích hợp
                                              if (todos.isNotEmpty) ...[
                                                const SizedBox(height: 12),
                                                Container(
                                                  padding:
                                                      const EdgeInsets.all(10),
                                                  decoration: BoxDecoration(
                                                    color: Colors.black
                                                        .withOpacity(0.22),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            14),
                                                  ),
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(
                                                        'Việc cần làm ($doneCount/${todos.length})',
                                                        style: const TextStyle(
                                                          color:
                                                              Color(0xFF34D399),
                                                          fontSize: 12,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                        ),
                                                      ),
                                                      const SizedBox(height: 6),
                                                      ...todos
                                                          .asMap()
                                                          .entries
                                                          .map((entry) {
                                                        final tIdx = entry.key;
                                                        final t = entry.value;
                                                        final isDone =
                                                            t['is_done'] ==
                                                                true;
                                                        return InkWell(
                                                          onTap: () =>
                                                              _toggleTodoInline(
                                                                  j, tIdx),
                                                          child: Padding(
                                                            padding:
                                                                const EdgeInsets
                                                                    .symmetric(
                                                                    vertical:
                                                                        3),
                                                            child: Row(
                                                              children: [
                                                                Icon(
                                                                  isDone
                                                                      ? Icons
                                                                          .check_box_rounded
                                                                      : Icons
                                                                          .check_box_outline_blank_rounded,
                                                                  size: 18,
                                                                  color: isDone
                                                                      ? const Color(
                                                                          0xFF34D399)
                                                                      : Colors
                                                                          .white60,
                                                                ),
                                                                const SizedBox(
                                                                    width: 8),
                                                                Expanded(
                                                                  child: Text(
                                                                    t['text'] ??
                                                                        '',
                                                                    style:
                                                                        TextStyle(
                                                                      color: isDone
                                                                          ? Colors
                                                                              .white38
                                                                          : Colors
                                                                              .white,
                                                                      fontSize:
                                                                          13,
                                                                      decoration: isDone
                                                                          ? TextDecoration
                                                                              .lineThrough
                                                                          : null,
                                                                    ),
                                                                    maxLines: 1,
                                                                    overflow:
                                                                        TextOverflow
                                                                            .ellipsis,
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
                            },
                          ),
                  ),
          ),
        ],
      ),
    );
  }
}