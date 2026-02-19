import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';

/// Tin nhắn từ API chat (backend MongoDB).
class ChatMessageItem {
  const ChatMessageItem({
    required this.id,
    required this.fromPhone,
    required this.toPhone,
    required this.text,
    required this.createdAt,
  });

  final String id;
  final String fromPhone;
  final String toPhone;
  final String text;
  final DateTime createdAt;

  factory ChatMessageItem.fromJson(Map<String, dynamic> json) {
    final createdAt = json['createdAt'];
    return ChatMessageItem(
      id: (json['id'] as String?) ?? '',
      fromPhone: (json['fromPhone'] as String?) ?? '',
      toPhone: (json['toPhone'] as String?) ?? '',
      text: (json['text'] as String?) ?? '',
      createdAt: createdAt is String
          ? DateTime.tryParse(createdAt) ?? DateTime.now().toUtc()
          : (createdAt is num
              ? DateTime.fromMillisecondsSinceEpoch(createdAt.toInt(), isUtc: true)
              : DateTime.now().toUtc()),
    );
  }
}

/// Gọi API chat backend: gửi tin, lấy danh sách tin. Dùng cho web và device (dual-write).
class ChatApiService {
  ChatApiService._();
  static final ChatApiService instance = ChatApiService._();

  /// POST /api/chat/send – lưu tin vào backend (web gửi, device dual-write).
  Future<({bool success, String? id, String? message})> sendMessage({
    required String fromPhone,
    required String toPhone,
    required String text,
  }) async {
    try {
      final res = await http.post(
        Uri.parse(ApiConfig.chatSend),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'fromPhone': fromPhone.trim(),
          'toPhone': toPhone.trim(),
          'text': text.trim(),
        }),
      );
      final map = jsonDecode(res.body) as Map<String, dynamic>? ?? {};
      final success = map['success'] == true;
      final message = map['message'] as String?;
      final id = map['id'] as String?;
      return (success: success, id: id, message: message);
    } catch (e) {
      return (success: false, id: null, message: e.toString());
    }
  }

  /// GET /api/chat/messages?phone=&peer=&limit=50 – lấy tin giữa hai số (web load + device merge).
  Future<({bool success, List<ChatMessageItem> messages, String? message})> getMessages({
    required String phone,
    required String peer,
    int limit = 50,
  }) async {
    try {
      final uri = Uri.parse(ApiConfig.chatMessages).replace(
        queryParameters: {
          'phone': phone.trim(),
          'peer': peer.trim(),
          'limit': limit.toString(),
        },
      );
      final res = await http.get(uri);
      final map = jsonDecode(res.body) as Map<String, dynamic>? ?? {};
      final success = map['success'] == true;
      final list = (map['messages'] as List<dynamic>?)
              ?.map((e) => ChatMessageItem.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [];
      final message = map['message'] as String?;
      return (success: success, messages: list, message: message);
    } catch (e) {
      return (success: false, messages: <ChatMessageItem>[], message: e.toString());
    }
  }
}
