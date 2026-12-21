import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';


class ApiService {
  // Thay 10.0.2.2 nếu dùng Android Emulator, hoặc IP máy tính nếu dùng máy thật
  static const String baseUrl = "http://127.0.0.1:5000/api";

  // Chuyển đường dẫn tương đối (/uploads/...) thành URL đầy đủ từ server
  static String resolveImageUrl(String path) {
    if (path.startsWith('http') || path.startsWith('data:image')) {
      return path;
    }
    final serverOrigin = baseUrl.replaceFirst(RegExp(r'/api/?$'), '');
    return '$serverOrigin$path';
  }

  final _storage = const FlutterSecureStorage();

  // ------------------------------------------------------------------
  // 1. API Đăng nhập
  // ------------------------------------------------------------------
  login(String username, String password) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'username': username, 'password': password}),
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        await _storage.write(key: 'jwt_token', value: data['access_token']);
        return {'success': true, 'message': data['message']};
      } else {
        return {
          'success': false,
          'message': data['message'] ?? 'Đăng nhập thất bại',
        };
      }
    } catch (e) {
      return {
        'success': false,
        'message': 'Không thể kết nối tới máy chủ (127.0.0.1:5000)',
      };
    }
  }

  // Lấy Token đã lưu
  getToken() async {
    return await _storage.read(key: 'jwt_token');
  }

  // Đăng xuất (Xóa token)
  logout() async {
    await _storage.delete(key: 'jwt_token');
  }

  // ------------------------------------------------------------------
  // 2. API Thêm tài khoản mới (Chỉ dành cho Admin)
  // ------------------------------------------------------------------
  createUser({
    required String username,
    required String email,
    required String password,
    String roleName = 'user',
  }) async {
    final token = await getToken();

    if (token == null) {
      return {'success': false, 'message': 'Chưa đăng nhập'};
    }

    final response = await http.post(
      Uri.parse('$baseUrl/users'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'username': username,
        'email': email,
        'password': password,
        'role_name': roleName,
      }),
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 201) {
      return {'success': true, 'message': data['message']};
    } else {
      return {
        'success': false,
        'message': data['message'] ?? 'Lỗi khi tạo tài khoản',
      };
    }
  }

  // ------------------------------------------------------------------
  // 3. API Đổi mật khẩu
  // ------------------------------------------------------------------
  changePassword({
    required String oldPassword,
    required String newPassword,
  }) async {
    final token = await getToken();

    if (token == null) {
      return {'success': false, 'message': 'Chưa đăng nhập'};
    }

    final response = await http.post(
      Uri.parse('$baseUrl/change-password'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'old_password': oldPassword,
        'new_password': newPassword,
      }),
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      return {'success': true, 'message': data['message']};
    } else {
      return {
        'success': false,
        'message': data['message'] ?? 'Đổi mật khẩu thất bại',
      };
    }
  }

  // Lấy thông tin cá nhân
  getProfile() async {
    final token = await getToken();
    if (token == null) return {'success': false, 'message': 'Chưa đăng nhập'};

    final response = await http.get(
      Uri.parse('$baseUrl/profile'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    final data = jsonDecode(response.body);
    if (response.statusCode == 200) {
      return {'success': true, 'data': data['data']};
    } else {
      return {
        'success': false,
        'message': data['message'] ?? 'Không thể lấy thông tin',
      };
    }
  }

  // ------------------------------------------------------------------
  // 4. Quản lý Ghi chú (Notes)
  // ------------------------------------------------------------------
  getMyNotes() async {
    final token = await getToken();
    final response = await http.get(
      Uri.parse('$baseUrl/notes'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return data['data'];
    }
    return [];
  }

getAllNotesAdmin() async {
    final token = await getToken();
    final response = await http.get(
      Uri.parse('$baseUrl/notes'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      return data['data'] ?? [];
    }
    return [];
  }

createNote(
    String title,
    String content, {
    bool isPinned = false,
    String color = '#38BDF8',
    String category = 'Cá nhân',
  }) async {
    final token = await getToken();
    final response = await http.post(
      Uri.parse('$baseUrl/notes'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'title': title,
        'content': content,
        'is_pinned': isPinned,
        'color': color,
        'category': category,
      }),
    );
    return jsonDecode(utf8.decode(response.bodyBytes));
  }

  updateNote(
    int id,
    String title,
    String content, {
    bool? isPinned,
    String? color,
    String? category,
  }) async {
    final token = await getToken();
    final response = await http.put(
      Uri.parse('$baseUrl/notes/$id'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'title': title,
        'content': content,
        if (isPinned != null) 'is_pinned': isPinned,
        if (color != null) 'color': color,
        if (category != null) 'category': category,
      }),
    );
    return jsonDecode(utf8.decode(response.bodyBytes));
  }

  deleteNote(int id) async {
    final token = await getToken();
    final response = await http.delete(
      Uri.parse('$baseUrl/notes/$id'),
      headers: {'Authorization': 'Bearer $token'},
    );
    final result = response.statusCode == 200;
    return {
      'success': result,
      'message': result ? "Xoá thành công." : "Xoá thất bại.",
    };
  }

  // ------------------------------------------------------------------
  // 5. API Quên mật khẩu & Đặt lại mật khẩu (OTP)
  // ------------------------------------------------------------------
  forgotPassword(String email) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/auth/forgot-password'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email}),
      );

      final data = jsonDecode(response.body);
      if (response.statusCode == 200) {
        return {'success': true, 'message': data['message'] ?? 'Đã gửi mã OTP'};
      } else {
        return {
          'success': false,
          'message': data['message'] ?? 'Không thể gửi mã OTP',
        };
      }
    } catch (e) {
      return {'success': false, 'message': 'Lỗi kết nối máy chủ: $e'};
    }
  }

  resetPassword(String email, String otp, String newPassword) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/auth/reset-password'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'email': email,
          'otp': otp,
          'new_password': newPassword,
        }),
      );

      final data = jsonDecode(response.body);
      if (response.statusCode == 200) {
        return {
          'success': true,
          'message': data['message'] ?? 'Đặt lại mật khẩu thành công',
        };
      } else {
        return {
          'success': false,
          'message': data['message'] ?? 'Đặt lại mật khẩu thất bại',
        };
      }
    } catch (e) {
      return {'success': false, 'message': 'Lỗi kết nối máy chủ: $e'};
    }
  }

  searchNotes(String query) async {
    final token = await getToken();
    final uri = Uri.parse('$baseUrl/notes/search')
        .replace(queryParameters: {'q': query});

    final response = await http.get(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return data['data'];
    }
    return [];
  }

  updateAvatar(String base64Avatar) async {
    try {
      final token = await getToken();
      if (token == null) {
        return {'success': false, 'message': 'Chưa đăng nhập'};
      }

      final response = await http.put(
        Uri.parse('$baseUrl/profile/avatar'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({'avatar': base64Avatar}),
      );

      final data = jsonDecode(response.body);
      if (response.statusCode == 200) {
        return {
          'success': true,
          'message': data['message'] ?? 'Cập nhật ảnh đại diện thành công',
          'avatar': data['avatar'],
        };
      } else {
        return {
          'success': false,
          'message': data['message'] ?? 'Cập nhật ảnh đại diện thất bại',
        };
      }
    } catch (e) {
      return {'success': false, 'message': 'Lỗi kết nối máy chủ: $e'};
    }
  }

  // ------------------------------------------------------------------
  // 6. Quản lý Nhật ký (Journals)
  // ------------------------------------------------------------------
  getJournals() async {
    try {
      final token = await getToken();
      final response = await http.get(
        Uri.parse('$baseUrl/journals'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['data'] ?? [];
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  createJournal({
    required String entryDate,
    required String title,
    required String content,
    required String mood,
    required List<String> images,
    List<String> audios = const [],
    required List<dynamic> todos,
    String visibility = 'private',
  }) async {
    try {
      final token = await getToken();
      final response = await http.post(
        Uri.parse('$baseUrl/journals'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'entry_date': entryDate,
          'title': title,
          'content': content,
          'mood': mood,
          'images': images,
          'audios': audios,
          'todos': todos,
          'visibility': visibility,
        }),
      );

      final data = jsonDecode(response.body);
      return {
        'success': response.statusCode == 201,
        'message': data['message'] ?? 'Lưu nhật ký thành công',
        'data': data['data'],
      };
    } catch (e) {
      return {'success': false, 'message': 'Lỗi kết nối: $e'};
    }
  }

  updateJournal({
    required int journalId,
    required String entryDate,
    required String title,
    required String content,
    required String mood,
    required List<String> images,
    List<String> audios = const [],
    required List<dynamic> todos,
    String visibility = 'private',
  }) async {
    try {
      final token = await getToken();
      final response = await http.put(
        Uri.parse('$baseUrl/journals/$journalId'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'entry_date': entryDate,
          'title': title,
          'content': content,
          'mood': mood,
          'images': images,
          'audios': audios,
          'todos': todos,
          'visibility': visibility,
        }),
      );

      final data = jsonDecode(response.body);
      return {
        'success': response.statusCode == 200,
        'message': data['message'] ?? 'Cập nhật nhật ký thành công',
        'data': data['data'],
      };
    } catch (e) {
      return {'success': false, 'message': 'Lỗi kết nối: $e'};
    }
  }

  deleteJournal(int journalId) async {
    try {
      final token = await getToken();
      final response = await http.delete(
        Uri.parse('$baseUrl/journals/$journalId'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      final data = jsonDecode(response.body);
      return {
        'success': response.statusCode == 200,
        'message': data['message'] ?? 'Đã xóa nhật ký',
      };
    } catch (e) {
      return {'success': false, 'message': 'Lỗi kết nối: $e'};
    }
  }

  // ------------------------------------------------------------------
  // 7. Cộng đồng, Theo dõi & Tương tác
  // ------------------------------------------------------------------
  getPublicFeed({
    int page = 1,
    int limit = 15,
    String filter = 'all',
    String mood = 'Tất cả',
    String query = '',
  }) async {
    try {
      final token = await getToken();
      final uri = Uri.parse('$baseUrl/feed').replace(queryParameters: {
        'page': '$page',
        'limit': '$limit',
        'filter': filter,
        if (mood.isNotEmpty && mood != 'Tất cả') 'mood': mood,
        if (query.trim().isNotEmpty) 'q': query.trim(),
      });

      final response = await http.get(
        uri,
        headers: {
          'Content-Type': 'application/json',
          if (token != null && token.isNotEmpty)
            'Authorization': 'Bearer $token',
        },
      );

      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode == 200) {
        return data;
      }
      return {
        'success': false,
        'message': data['message'] ?? 'Không thể tải bảng tin',
      };
    } catch (e) {
      return {'success': false, 'message': 'Lỗi kết nối: $e'};
    }
  }

  getUserPublicProfile(int userId) async {
    try {
      final token = await getToken();
      final response = await http.get(
        Uri.parse('$baseUrl/users/$userId/public-profile'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
      return jsonDecode(utf8.decode(response.bodyBytes));
    } catch (e) {
      return {'success': false, 'message': 'Lỗi kết nối: $e'};
    }
  }

  toggleUserFollow(int userId) async {
    try {
      final token = await getToken();
      final response = await http.post(
        Uri.parse('$baseUrl/users/$userId/follow'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
      return jsonDecode(utf8.decode(response.bodyBytes));
    } catch (e) {
      return {'success': false, 'message': 'Lỗi kết nối: $e'};
    }
  }

  toggleJournalReaction(int journalId) async {
    try {
      final token = await getToken();
      final response = await http.post(
        Uri.parse('$baseUrl/journals/$journalId/react'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
      return jsonDecode(utf8.decode(response.bodyBytes));
    } catch (e) {
      return {'success': false, 'message': 'Lỗi kết nối: $e'};
    }
  }

  getJournalComments(int journalId) async {
    try {
      final token = await getToken();
      final response = await http.get(
        Uri.parse('$baseUrl/journals/$journalId/comments'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode == 200) {
        return data['data'] ?? [];
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  addJournalComment(
    int journalId,
    String content, {
    String commentType = 'text',
    String? imageBase64,
    String? audioBase64,
    String? gifUrl,
    int audioDuration = 0,
    int? replyToId,
  }) async {
    try {
      final headers = await _getHeaders();
      final response = await http.post(
        Uri.parse('$baseUrl/journals/$journalId/comments'),
        headers: headers,
        body: jsonEncode({
          'comment_type': commentType,
          'content': content,
          if (imageBase64 != null) 'image': imageBase64,
          if (audioBase64 != null) 'audio': audioBase64,
          if (gifUrl != null) 'gif_url': gifUrl,
          'audio_duration': audioDuration,
          if (replyToId != null) 'reply_to_id': replyToId,
        }),
      );
      return jsonDecode(utf8.decode(response.bodyBytes));
    } catch (e) {
      return {'success': false, 'message': 'Lỗi kết nối: $e'};
    }
  }

  reactJournalComment(int commentId, String reaction) async {
    try {
      final headers = await _getHeaders();
      final response = await http.post(
        Uri.parse('$baseUrl/comments/$commentId/react'),
        headers: headers,
        body: jsonEncode({'reaction': reaction}),
      );
      return jsonDecode(utf8.decode(response.bodyBytes));
    } catch (e) {
      return {'success': false, 'message': 'Lỗi kết nối: $e'};
    }
  }

  getUserFollowers(int userId) async {
    try {
      final token = await getToken();
      final response = await http.get(
        Uri.parse('$baseUrl/users/$userId/followers'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode == 200) {
        return data['data'] ?? [];
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  getUserFollowing(int userId) async {
    try {
      final token = await getToken();
      final response = await http.get(
        Uri.parse('$baseUrl/users/$userId/following'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode == 200) {
        return data['data'] ?? [];
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  getJournalDetail(int journalId) async {
    try {
      final token = await getToken();
      final response = await http.get(
        Uri.parse('$baseUrl/journals/$journalId'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
      return jsonDecode(utf8.decode(response.bodyBytes));
    } catch (e) {
      return {'success': false, 'message': 'Lỗi kết nối: $e'};
    }
  }

  getJournalLikers(int journalId) async {
    try {
      final token = await getToken();
      final response = await http.get(
        Uri.parse('$baseUrl/journals/$journalId/likers'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode == 200) {
        return data['data'] ?? [];
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  updateComment(int commentId, String content) async {
    try {
      final token = await getToken();
      final response = await http.put(
        Uri.parse('$baseUrl/comments/$commentId'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({'content': content}),
      );
      return jsonDecode(utf8.decode(response.bodyBytes));
    } catch (e) {
      return {'success': false, 'message': 'Lỗi kết nối: $e'};
    }
  }

  deleteComment(int commentId) async {
    try {
      final token = await getToken();
      final response = await http.delete(
        Uri.parse('$baseUrl/comments/$commentId'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
      return jsonDecode(utf8.decode(response.bodyBytes));
    } catch (e) {
      return {'success': false, 'message': 'Lỗi kết nối: $e'};
    }
  }

  getMutualFriends() async {
    try {
      final token = await getToken();
      final response = await http.get(
        Uri.parse('$baseUrl/users/friends'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode == 200) {
        return data['data'] ?? [];
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  // ------------------------------------------------------------------
  // 8. Thông báo (Notifications)
  // ------------------------------------------------------------------
  getNotifications() async {
    try {
      final token = await getToken();
      final response = await http.get(
        Uri.parse('$baseUrl/notifications'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
      return jsonDecode(utf8.decode(response.bodyBytes));
    } catch (e) {
      return {'success': false, 'unread_count': 0, 'data': []};
    }
  }

  markAllNotificationsRead() async {
    try {
      final token = await getToken();
      final response = await http.post(
        Uri.parse('$baseUrl/notifications/read-all'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
      return jsonDecode(utf8.decode(response.bodyBytes));
    } catch (e) {
      return {'success': false};
    }
  }

  markNotificationRead(int notifId) async {
    try {
      final token = await getToken();
      final response = await http.post(
        Uri.parse('$baseUrl/notifications/$notifId/read'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
      return jsonDecode(utf8.decode(response.bodyBytes));
    } catch (e) {
      return {'success': false};
    }
  }

  // ------------------------------------------------------------------
  // 9. Nhắn tin trực tiếp (Messages)
  // ------------------------------------------------------------------
  getConversations() async {
    try {
      final token = await getToken();
      final response = await http.get(
        Uri.parse('$baseUrl/messages/conversations'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
      return jsonDecode(utf8.decode(response.bodyBytes));
    } catch (e) {
      return {'success': false, 'total_unread': 0, 'data': []};
    }
  }

  getChatMessages(int partnerId) async {
    try {
      final token = await getToken();
      final response = await http.get(
        Uri.parse('$baseUrl/messages/$partnerId'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
      return jsonDecode(utf8.decode(response.bodyBytes));
    } catch (e) {
      return {'success': false, 'data': []};
    }
  }

_getHeaders() async {
    final token = await getToken();
    return <String, String>{
      'Content-Type': 'application/json',
      if (token != null && token.toString().isNotEmpty)
        'Authorization': 'Bearer $token',
    };
  }

  reactChatMessage(int msgId, String reaction) async {
    try {
      final headers = await _getHeaders();
      final res = await http.post(
        Uri.parse('$baseUrl/messages/item/$msgId/react'),
        headers: headers,
        body: jsonEncode({'reaction': reaction}),
      );
      return jsonDecode(utf8.decode(res.bodyBytes));
    } catch (e) {
      return {'success': false, 'message': 'Lỗi kết nối: $e'};
    }
  }

  recallChatMessage(int msgId) async {
    try {
      final headers = await _getHeaders();
      final res = await http.post(
        Uri.parse('$baseUrl/messages/item/$msgId/recall'),
        headers: headers,
      );
      return jsonDecode(utf8.decode(res.bodyBytes));
    } catch (e) {
      return {'success': false, 'message': 'Lỗi kết nối: $e'};
    }
  }
  sendChatMessage(
    int partnerId,
    String content, {
    String msgType = 'text',
    String? imageBase64,
    String? audioBase64,
    String? gifUrl,
    int audioDuration = 0,
    int? replyToId,
  }) async {
    try {
      final headers = await _getHeaders();
      final res = await http.post(
        Uri.parse('$baseUrl/messages/$partnerId'),
        headers: headers,
        body: jsonEncode({
          'msg_type': msgType,
          'content': content,
          if (imageBase64 != null) 'image': imageBase64,
          if (audioBase64 != null) 'audio': audioBase64,
          if (gifUrl != null) 'gif_url': gifUrl,
          'audio_duration': audioDuration,
          if (replyToId != null) 'reply_to_id': replyToId,
        }),
      );
      return jsonDecode(utf8.decode(res.bodyBytes));
    } catch (e) {
      return {'success': false, 'message': 'Lỗi kết nối: $e'};
    }
  }
  editChatMessage(int msgId, String content) async {
    try {
      final headers = await _getHeaders();
      final res = await http.put(
        Uri.parse('$baseUrl/messages/item/$msgId'),
        headers: headers,
        body: jsonEncode({'content': content}),
      );
      return jsonDecode(utf8.decode(res.bodyBytes));
    } catch (e) {
      return {'success': false, 'message': 'Lỗi kết nối: $e'};
    }
  }
}