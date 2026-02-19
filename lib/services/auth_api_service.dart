import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';

/// Kết quả đăng nhập từ backend (Mesibo token + uid, address).
class LoginResult {
  const LoginResult({
    required this.success,
    required this.uid,
    required this.address,
    required this.token,
    this.appId,
    this.message,
    this.error,
  });

  final bool success;
  final int uid;
  final String address;
  final String token;
  final String? appId;
  final String? message;
  /// Mã lỗi từ backend, ví dụ: PHONE_EXISTS, INVALID_OTP, USER_NOT_FOUND.
  final String? error;

  factory LoginResult.fromJson(Map<String, dynamic> json) {
    return LoginResult(
      success: json['success'] == true,
      uid: (json['uid'] as num?)?.toInt() ?? 0,
      address: (json['address'] as String?) ?? '',
      token: (json['token'] as String?) ?? '',
      appId: json['appId'] as String?,
      message: json['message'] as String?,
      error: json['error'] as String?,
    );
  }
}

/// Gọi backend Node.js: login -> lấy Mesibo token cho chat/call/video.
class AuthApiService {
  AuthApiService._();
  static final AuthApiService instance = AuthApiService._();

  /// POST /api/auth/login – phone + mật khẩu. Trả về Mesibo token.
  Future<LoginResult> login({
    required String phone,
    required String password,
  }) async {
    try {
      final res = await http.post(
        Uri.parse(ApiConfig.authLogin),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'phone': phone.trim(),
          'password': password,
        }),
      );
      final map = jsonDecode(res.body) as Map<String, dynamic>? ?? {};
      final result = LoginResult.fromJson(map);
      if (!result.success && result.message == null && map['message'] != null) {
        return LoginResult(
          success: false,
          uid: 0,
          address: '',
          token: '',
          message: map['message'] as String?,
        );
      }
      return result;
    } catch (e) {
      return LoginResult(
        success: false,
        uid: 0,
        address: '',
        token: '',
        message: e.toString(),
      );
    }
  }

  /// POST /api/auth/register – OTP 111111 + mật khẩu + tên. Trả về Mesibo token.
  Future<LoginResult> register({
    required String phone,
    required String otp,
    required String password,
    required String name,
  }) async {
    try {
      final res = await http.post(
        Uri.parse(ApiConfig.authRegister),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'phone': phone.trim(),
          'otp': otp.trim(),
          'password': password,
          'name': name.trim(),
        }),
      );
      final map = jsonDecode(res.body) as Map<String, dynamic>? ?? {};
      final result = LoginResult.fromJson(map);
      if (!result.success && (result.message == null || result.error == null) && (map['message'] != null || map['error'] != null)) {
        return LoginResult(
          success: false,
          uid: 0,
          address: '',
          token: '',
          message: map['message'] as String?,
          error: map['error'] as String?,
        );
      }
      return result;
    } catch (e) {
      return LoginResult(
        success: false,
        uid: 0,
        address: '',
        token: '',
        message: e.toString(),
      );
    }
  }

  /// POST /api/auth/reset-password – quên mật khẩu: OTP 111111 + mật khẩu mới.
  Future<({bool success, String? message})> resetPassword({
    required String phone,
    required String otp,
    required String newPassword,
  }) async {
    try {
      final res = await http.post(
        Uri.parse(ApiConfig.authResetPassword),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'phone': phone.trim(),
          'otp': otp.trim(),
          'newPassword': newPassword,
        }),
      );
      final map = jsonDecode(res.body) as Map<String, dynamic>? ?? {};
      final success = map['success'] == true;
      final message = map['message'] as String?;
      return (success: success, message: message);
    } catch (e) {
      return (success: false, message: e.toString());
    }
  }

  /// Lấy lại Mesibo token theo address/phone.
  Future<LoginResult> getMesiboToken(String address) async {
    try {
      final res = await http.post(
        Uri.parse(ApiConfig.authMesiboToken),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'address': address.trim(), 'phone': address.trim()}),
      );
      final map = jsonDecode(res.body) as Map<String, dynamic>? ?? {};
      return LoginResult.fromJson(map);
    } catch (e) {
      return LoginResult(
        success: false,
        uid: 0,
        address: '',
        token: '',
        message: e.toString(),
      );
    }
  }
}
