/// Cấu hình API backend.
///
/// Lỗi "No route to host" (errno 113) = thiết bị không kết nối được tới [baseUrl].
/// - **Android emulator**: dùng `http://10.0.2.2:3000` (10.0.2.2 = máy host).
/// - **iOS simulator**: dùng `http://127.0.0.1:3000`.
/// - **Điện thoại thật**: dùng IP máy tính chạy backend, cùng WiFi (vd: 192.168.1.x:3000).
///   Mở CMD: `ipconfig` (Windows) hoặc `ifconfig` (Mac/Linux) để xem IP. Mở Windows Firewall cho port 3000.
class ApiConfig {
  ApiConfig._();

  /// true = Android emulator (10.0.2.2); false = điện thoại thật (dùng [_deviceHostIp]).
  static const bool _useEmulatorHost = false;
  /// IP máy tính chạy backend khi test trên điện thoại thật (phải cùng WiFi). Chạy `ipconfig` (Windows) để xem IP.
  static const String _deviceHostIp = '172.10.11.121';

  static final String baseUrl = _useEmulatorHost
      ? 'http://10.0.2.2:3000'
      : 'http://$_deviceHostIp:3000';

  static String get authLogin => '$baseUrl/api/auth/login';
  static String get authRegister => '$baseUrl/api/auth/register';
  static String get authVerifyOtp => '$baseUrl/api/auth/verify-otp';
  static String get authResetPassword => '$baseUrl/api/auth/reset-password';
  static String get authMesiboToken => '$baseUrl/api/auth/mesibo-token';
  static String get userProfile => '$baseUrl/api/user/profile';
  static String get userUploadAvatar => '$baseUrl/api/user/upload-avatar';

  // Bạn bè
  static String get friendsList => '$baseUrl/api/friends';
  static String get friendsRequest => '$baseUrl/api/friends/request';
  static String get friendsAccept => '$baseUrl/api/friends/accept';
  static String get friendsReject => '$baseUrl/api/friends/reject';
  static String get friendsReceivedRequests => '$baseUrl/api/friends/requests/received';
  static String get friendsSentRequests => '$baseUrl/api/friends/requests/sent';

  // Chat (web dùng API; device dual-write để web thấy tin)
  static String get chatSend => '$baseUrl/api/chat/send';
  static String get chatMessages => '$baseUrl/api/chat/messages';

  static String profileImageUrl(String? path) {
    if (path == null || path.isEmpty) return '';
    if (path.startsWith('http')) return path;
    return path.startsWith('/') ? '$baseUrl$path' : '$baseUrl/$path';
  }
}
