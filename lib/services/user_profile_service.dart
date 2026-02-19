import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';

/// Kết quả profile từ backend (chỉ lưu đường dẫn ảnh, không lưu file).
class UserProfile {
  const UserProfile({
    required this.name,
    required this.status,
    required this.image,
    required this.phone,
  });

  final String name;
  final String status;
  final String image;
  final String phone;

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      name: (json['name'] as String?) ?? '',
      status: (json['status'] as String?) ?? '',
      image: (json['image'] as String?) ?? '',
      phone: (json['phone'] as String?) ?? '',
    );
  }
}

/// Lấy / cập nhật profile, upload avatar. Image chỉ lưu đường dẫn (URL/path).
class UserProfileService {
  UserProfileService._();
  static final UserProfileService instance = UserProfileService._();

  /// GET /api/user/profile?address=xxx
  Future<UserProfile?> getProfile(String address) async {
    try {
      final uri = Uri.parse(ApiConfig.userProfile).replace(
        queryParameters: {'address': address.trim()},
      );
      final res = await http.get(uri);
      final map = jsonDecode(res.body) as Map<String, dynamic>?;
      if (map == null || map['success'] != true) return null;
      return UserProfile.fromJson(map);
    } catch (_) {
      return null;
    }
  }

  /// POST /api/user/profile – cập nhật name và/hoặc image (đường dẫn).
  Future<bool> updateProfile({
    required String address,
    String? name,
    String? image,
    String? status,
  }) async {
    try {
      final body = <String, dynamic>{'address': address.trim()};
      if (name != null) body['name'] = name;
      if (image != null) body['image'] = image;
      if (status != null) body['status'] = status;
      final res = await http.post(
        Uri.parse(ApiConfig.userProfile),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(body),
      );
      final map = jsonDecode(res.body) as Map<String, dynamic>?;
      return map?['success'] == true;
    } catch (_) {
      return false;
    }
  }

  /// POST /api/user/upload-avatar (multipart). Trả về đường dẫn ảnh để lưu vào profile.
  Future<String?> uploadAvatar(File file) async {
    try {
      final uri = Uri.parse(ApiConfig.userUploadAvatar);
      final request = http.MultipartRequest('POST', uri);
      request.files.add(await http.MultipartFile.fromPath('file', file.path));
      final streamed = await request.send();
      final res = await http.Response.fromStream(streamed);
      final map = jsonDecode(res.body) as Map<String, dynamic>?;
      if (map?['success'] == true && map?['image'] != null) {
        return map!['image'] as String;
      }
      return null;
    } catch (_) {
      return null;
    }
  }
}
