import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'friends_api_service.dart';

const _keyCurrentUser = 'cache_current_user';
const _keyFriends = 'cache_friends';
const _keyFriendsTs = 'cache_friends_ts';
const _keyConversations = 'cache_conversations';
const _keyConversationsTs = 'cache_conversations_ts';
const _keyReceivedRequests = 'cache_received_requests';
const _keyReceivedRequestsTs = 'cache_received_requests_ts';

/// Cache thông tin user hiện tại (phone, name, image, status) – hiển thị ngay khi mở app.
class CachedUser {
  const CachedUser({
    required this.phone,
    this.name = '',
    this.image = '',
    this.status = '',
  });

  final String phone;
  final String name;
  final String image;
  final String status;

  Map<String, dynamic> toJson() => {'phone': phone, 'name': name, 'image': image, 'status': status};

  static CachedUser? fromJson(Map<String, dynamic>? json) {
    if (json == null || json['phone'] == null) return null;
    return CachedUser(
      phone: json['phone'] as String,
      name: (json['name'] as String?) ?? '',
      image: (json['image'] as String?) ?? '',
      status: (json['status'] as String?) ?? '',
    );
  }
}

/// Một item trong danh sách hội thoại (cache local, kiểu Zalo).
class CachedConversation {
  const CachedConversation({
    required this.peerAddress,
    required this.peerName,
    this.peerImage = '',
    this.lastMessage = '',
    this.lastTime,
    this.unread = 0,
    this.isOnline = false,
  });

  final String peerAddress;
  final String peerName;
  final String peerImage;
  final String lastMessage;
  final DateTime? lastTime;
  final int unread;
  final bool isOnline;

  Map<String, dynamic> toJson() => {
        'peerAddress': peerAddress,
        'peerName': peerName,
        'peerImage': peerImage,
        'lastMessage': lastMessage,
        'lastTime': lastTime?.toIso8601String(),
        'unread': unread,
        'isOnline': isOnline,
      };

  static CachedConversation fromJson(Map<String, dynamic> json) {
    return CachedConversation(
      peerAddress: (json['peerAddress'] as String?) ?? '',
      peerName: (json['peerName'] as String?) ?? '',
      peerImage: (json['peerImage'] as String?) ?? '',
      lastMessage: (json['lastMessage'] as String?) ?? '',
      lastTime: json['lastTime'] != null ? DateTime.tryParse(json['lastTime'].toString()) : null,
      unread: (json['unread'] as num?)?.toInt() ?? 0,
      isOnline: json['isOnline'] == true,
    );
  }
}

/// Lưu / đọc cache local (bạn bè, user, danh sách hội thoại) – mở app mượt như Zalo.
class LocalCacheService {
  LocalCacheService._();
  static final LocalCacheService instance = LocalCacheService._();

  Future<SharedPreferences> get _prefs async => SharedPreferences.getInstance();

  /// User hiện tại (sau khi đăng nhập / restore).
  Future<void> setCurrentUser(CachedUser user) async {
    final prefs = await _prefs;
    await prefs.setString(_keyCurrentUser, jsonEncode(user.toJson()));
  }

  Future<CachedUser?> getCurrentUser() async {
    final prefs = await _prefs;
    final raw = prefs.getString(_keyCurrentUser);
    if (raw == null) return null;
    try {
      return CachedUser.fromJson(jsonDecode(raw) as Map<String, dynamic>?);
    } catch (_) {
      return null;
    }
  }

  Future<void> clearCurrentUser() async {
    final prefs = await _prefs;
    await prefs.remove(_keyCurrentUser);
  }

  /// Danh sách bạn bè (cache). Stale sau 5 phút vẫn hiển thị, refresh nền.
  Future<void> setFriends(List<FriendUser> friends) async {
    final prefs = await _prefs;
    final list = friends.map((e) => e.toJson()).toList();
    await prefs.setString(_keyFriends, jsonEncode(list));
    await prefs.setString(_keyFriendsTs, DateTime.now().toIso8601String());
  }

  Future<List<FriendUser>> getCachedFriends() async {
    final prefs = await _prefs;
    final raw = prefs.getString(_keyFriends);
    if (raw == null) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>? ?? [];
      return list.map((e) => FriendUser.fromJson(e as Map<String, dynamic>)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<DateTime?> getFriendsCacheTime() async {
    final prefs = await _prefs;
    final s = prefs.getString(_keyFriendsTs);
    return s != null ? DateTime.tryParse(s) : null;
  }

  /// Danh sách hội thoại (cache).
  Future<void> setConversations(List<CachedConversation> list) async {
    final prefs = await _prefs;
    await prefs.setString(_keyConversations, jsonEncode(list.map((e) => e.toJson()).toList()));
    await prefs.setString(_keyConversationsTs, DateTime.now().toIso8601String());
  }

  Future<List<CachedConversation>> getCachedConversations() async {
    final prefs = await _prefs;
    final raw = prefs.getString(_keyConversations);
    if (raw == null) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>? ?? [];
      return list.map((e) => CachedConversation.fromJson(e as Map<String, dynamic>)).toList();
    } catch (_) {
      return [];
    }
  }

  /// Cập nhật 1 hội thoại (last message, time, unread) – merge vào list cache.
  Future<void> updateConversation(CachedConversation conv) async {
    final list = await getCachedConversations();
    final idx = list.indexWhere((c) => c.peerAddress == conv.peerAddress);
    final updated = List<CachedConversation>.from(list);
    if (idx >= 0) {
      updated[idx] = conv;
    } else {
      updated.insert(0, conv);
    }
    await setConversations(updated);
  }

  /// Lời mời đã nhận (cache) – lưu dạng { id, from, message, createdAt }.
  Future<void> setReceivedRequests(List<Map<String, dynamic>> list) async {
    final prefs = await _prefs;
    await prefs.setString(_keyReceivedRequests, jsonEncode(list));
    await prefs.setString(_keyReceivedRequestsTs, DateTime.now().toIso8601String());
  }

  Future<List<Map<String, dynamic>>> getCachedReceivedRequests() async {
    final prefs = await _prefs;
    final raw = prefs.getString(_keyReceivedRequests);
    if (raw == null) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>? ?? [];
      return list.map((e) => e as Map<String, dynamic>).toList();
    } catch (_) {
      return [];
    }
  }

  /// Xóa toàn bộ cache (khi đăng xuất).
  Future<void> clearAll() async {
    final prefs = await _prefs;
    await prefs.remove(_keyCurrentUser);
    await prefs.remove(_keyFriends);
    await prefs.remove(_keyFriendsTs);
    await prefs.remove(_keyConversations);
    await prefs.remove(_keyConversationsTs);
    await prefs.remove(_keyReceivedRequests);
    await prefs.remove(_keyReceivedRequestsTs);
  }
}
