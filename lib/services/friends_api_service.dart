import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';

class FriendUser {
  const FriendUser({
    required this.id,
    required this.phone,
    required this.name,
    this.status = '',
    this.image = '',
    this.mesiboUid,
    this.mesiboAddress = '',
  });

  final String id;
  final String phone;
  final String name;
  final String status;
  final String image;
  final int? mesiboUid;
  final String mesiboAddress;

  factory FriendUser.fromJson(Map<String, dynamic> json) {
    return FriendUser(
      id: (json['id'] as String?) ?? '',
      phone: (json['phone'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      status: (json['status'] as String?) ?? '',
      image: (json['image'] as String?) ?? '',
      mesiboUid: (json['mesiboUid'] as num?)?.toInt(),
      mesiboAddress: (json['mesiboAddress'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'phone': phone,
        'name': name,
        'status': status,
        'image': image,
        'mesiboUid': mesiboUid,
        'mesiboAddress': mesiboAddress,
      };
}

class FriendRequestItem {
  const FriendRequestItem({
    required this.from,
    required this.to,
    required this.status,
    this.message = '',
    this.createdAt,
  });

  final FriendUser from;
  final FriendUser to;
  final String status;
  final String message;
  final DateTime? createdAt;

  factory FriendRequestItem.fromJson(Map<String, dynamic> json) {
    return FriendRequestItem(
      from: FriendUser.fromJson((json['from'] as Map<String, dynamic>?) ?? {}),
      to: FriendUser.fromJson((json['to'] as Map<String, dynamic>?) ?? {}),
      status: (json['status'] as String?) ?? 'pending',
      message: (json['message'] as String?) ?? '',
      createdAt: json['createdAt'] != null ? DateTime.tryParse(json['createdAt'].toString()) : null,
    );
  }
}

/// Received request: API trả { id, from, message, createdAt }.
class ReceivedRequestItem {
  const ReceivedRequestItem({
    this.id = '',
    required this.from,
    this.message = '',
    this.createdAt,
  });
  final String id;
  final FriendUser from;
  final String message;
  final DateTime? createdAt;
  factory ReceivedRequestItem.fromJson(Map<String, dynamic> json) {
    return ReceivedRequestItem(
      id: (json['id'] as String?) ?? '',
      from: FriendUser.fromJson((json['from'] as Map<String, dynamic>?) ?? {}),
      message: (json['message'] as String?) ?? '',
      createdAt: json['createdAt'] != null ? DateTime.tryParse(json['createdAt'].toString()) : null,
    );
  }
}

/// Sent request: API trả { id, to, message, createdAt }.
class SentRequestItem {
  const SentRequestItem({
    this.id = '',
    required this.to,
    this.message = '',
    this.createdAt,
  });
  final String id;
  final FriendUser to;
  final String message;
  final DateTime? createdAt;
  factory SentRequestItem.fromJson(Map<String, dynamic> json) {
    return SentRequestItem(
      id: (json['id'] as String?) ?? '',
      to: FriendUser.fromJson((json['to'] as Map<String, dynamic>?) ?? {}),
      message: (json['message'] as String?) ?? '',
      createdAt: json['createdAt'] != null ? DateTime.tryParse(json['createdAt'].toString()) : null,
    );
  }
}

class FriendsApiService {
  FriendsApiService._();
  static final FriendsApiService instance = FriendsApiService._();

  Future<({bool success, String? error})> sendRequest({
    required String fromPhone,
    required String toPhone,
    String? message,
  }) async {
    try {
      final res = await http.post(
        Uri.parse(ApiConfig.friendsRequest),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'fromPhone': fromPhone.trim(),
          'toPhone': toPhone.trim(),
          if (message != null && message.isNotEmpty) 'message': message,
        }),
      );
      final map = jsonDecode(res.body) as Map<String, dynamic>? ?? {};
      if (map['success'] == true) return (success: true, error: null);
      return (success: false, error: map['message'] as String? ?? map['error']?.toString());
    } catch (e) {
      return (success: false, error: e.toString());
    }
  }

  Future<({bool success, String? error})> accept({
    required String fromPhone,
    required String toPhone,
  }) async {
    try {
      final res = await http.post(
        Uri.parse(ApiConfig.friendsAccept),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'fromPhone': fromPhone.trim(),
          'toPhone': toPhone.trim(),
        }),
      );
      final map = jsonDecode(res.body) as Map<String, dynamic>? ?? {};
      if (map['success'] == true) return (success: true, error: null);
      return (success: false, error: map['message'] as String? ?? map['error']?.toString());
    } catch (e) {
      return (success: false, error: e.toString());
    }
  }

  Future<({bool success, String? error})> reject({
    required String fromPhone,
    required String toPhone,
  }) async {
    try {
      final res = await http.post(
        Uri.parse(ApiConfig.friendsReject),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'fromPhone': fromPhone.trim(),
          'toPhone': toPhone.trim(),
        }),
      );
      final map = jsonDecode(res.body) as Map<String, dynamic>? ?? {};
      if (map['success'] == true) return (success: true, error: null);
      return (success: false, error: map['message'] as String? ?? map['error']?.toString());
    } catch (e) {
      return (success: false, error: e.toString());
    }
  }

  Future<({bool success, List<FriendUser> friends, String? error})> getFriends(String phone) async {
    try {
      final uri = Uri.parse(ApiConfig.friendsList).replace(queryParameters: {'phone': phone.trim()});
      final res = await http.get(uri);
      final map = jsonDecode(res.body) as Map<String, dynamic>? ?? {};
      if (map['success'] != true) {
        return (success: false, friends: <FriendUser>[], error: map['message'] as String? ?? map['error']?.toString());
      }
      final list = (map['friends'] as List<dynamic>?) ?? [];
      final friends = list.map((e) => FriendUser.fromJson((e as Map<String, dynamic>))).toList();
      return (success: true, friends: friends, error: null);
    } catch (e) {
      return (success: false, friends: <FriendUser>[], error: e.toString());
    }
  }

  Future<({bool success, List<ReceivedRequestItem> list, String? error})> getReceivedRequests(String phone) async {
    try {
      final uri = Uri.parse(ApiConfig.friendsReceivedRequests).replace(queryParameters: {'phone': phone.trim()});
      final res = await http.get(uri);
      final map = jsonDecode(res.body) as Map<String, dynamic>? ?? {};
      if (map['success'] != true) {
        return (success: false, list: <ReceivedRequestItem>[], error: map['message'] as String? ?? map['error']?.toString());
      }
      final raw = (map['requests'] as List<dynamic>?) ?? [];
      final list = raw.map((e) => ReceivedRequestItem.fromJson((e as Map<String, dynamic>))).toList();
      return (success: true, list: list, error: null);
    } catch (e) {
      return (success: false, list: <ReceivedRequestItem>[], error: e.toString());
    }
  }

  Future<({bool success, List<SentRequestItem> list, String? error})> getSentRequests(String phone) async {
    try {
      final uri = Uri.parse(ApiConfig.friendsSentRequests).replace(queryParameters: {'phone': phone.trim()});
      final res = await http.get(uri);
      final map = jsonDecode(res.body) as Map<String, dynamic>? ?? {};
      if (map['success'] != true) {
        return (success: false, list: <SentRequestItem>[], error: map['message'] as String? ?? map['error']?.toString());
      }
      final raw = (map['requests'] as List<dynamic>?) ?? [];
      final list = raw.map((e) => SentRequestItem.fromJson((e as Map<String, dynamic>))).toList();
      return (success: true, list: list, error: null);
    } catch (e) {
      return (success: false, list: <SentRequestItem>[], error: e.toString());
    }
  }
}
