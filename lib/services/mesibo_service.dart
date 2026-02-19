import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show PlatformException;
import 'package:mesibo_flutter_sdk/mesibo.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _keyToken = 'mesibo_token';
const String _keyAddress = 'mesibo_address';
const String _keyUid = 'mesibo_uid';
const String _keyAppId = 'mesibo_app_id';

/// Trạng thái kết nối Mesibo: ONLINE(1) / READY = đã kết nối, còn lại = offline/đang kết nối/lỗi.
bool isMesiboStatusOnline(int status) {
  return status == Mesibo.MESIBO_STATUS_ONLINE || status == Mesibo.MESIBO_STATUS_READY;
}

/// Mesibo: chat (gửi/nhận), session lưu local, listener gọi callback để UI cập nhật.
class MesiboService {
  MesiboService._();
  static final MesiboService instance = MesiboService._();

  bool _started = false;
  Mesibo? _mesibo;
  _MesiboListenerImpl? _listenerImpl;

  /// Trạng thái kết nối hiện tại (Mesibo_onConnectionStatus). UI listen để hiển thị Đang hoạt động / Offline.
  int _connectionStatus = Mesibo.MESIBO_STATUS_OFFLINE;
  int get connectionStatus => _connectionStatus;
  bool get isConnectionOnline => isMesiboStatusOnline(_connectionStatus);

  final List<void Function(MesiboMessage)> _onMessageListeners = [];
  final List<void Function(MesiboMessage)> _onMessageStatusListeners = [];
  final List<void Function(int)> _onConnectionStatusListeners = [];

  void addMessageListener(void Function(MesiboMessage) cb) {
    _onMessageListeners.add(cb);
  }

  void removeMessageListener(void Function(MesiboMessage) cb) {
    _onMessageListeners.remove(cb);
  }

  void addMessageStatusListener(void Function(MesiboMessage) cb) {
    _onMessageStatusListeners.add(cb);
  }

  void removeMessageStatusListener(void Function(MesiboMessage) cb) {
    _onMessageStatusListeners.remove(cb);
  }

  void addConnectionStatusListener(void Function(int) cb) {
    _onConnectionStatusListeners.add(cb);
  }

  void removeConnectionStatusListener(void Function(int) cb) {
    _onConnectionStatusListeners.remove(cb);
  }

  void _notifyMessage(MesiboMessage message) {
    for (final cb in List<void Function(MesiboMessage)>.from(_onMessageListeners)) {
      try {
        cb(message);
      } catch (_) {}
    }
  }

  void _notifyMessageStatus(MesiboMessage message) {
    for (final cb in List<void Function(MesiboMessage)>.from(_onMessageStatusListeners)) {
      try {
        cb(message);
      } catch (_) {}
    }
  }

  void _notifyConnectionStatus(int status) {
    _connectionStatus = status;
    for (final cb in List<void Function(int)>.from(_onConnectionStatusListeners)) {
      try {
        cb(status);
      } catch (_) {}
    }
  }

  /// Init Mesibo theo tài liệu: setAccessToken → setDatabase → setListener → start.
  /// appId khi tạo token (backend) phải trùng Android applicationId / iOS Bundle ID thì mới online.
  /// Trên Flutter Web không có platform channel → chỉ lưu session vào prefs.
  Future<bool> init({
    required String token,
    required String address,
    int uid = 0,
    String? appId,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyToken, token);
      await prefs.setString(_keyAddress, address);
      await prefs.setInt(_keyUid, uid);
      if (appId != null) await prefs.setString(_keyAppId, appId);
      _started = true;
      _connectionStatus = Mesibo.MESIBO_STATUS_OFFLINE;

      if (kIsWeb) {
        return true;
      }
      final mesibo = Mesibo.getInstance();
      _mesibo = mesibo;
      await mesibo.setAccessToken(token);
      await mesibo.setDatabase('mesibo_${address}_$uid.db');
      _listenerImpl = _MesiboListenerImpl(instance);
      mesibo.setListener(_listenerImpl!);
      await mesibo.start();
      return true;
    } on PlatformException {
      _connectionStatus = Mesibo.MESIBO_STATUS_AUTHFAIL;
      return false;
    } catch (e) {
      _connectionStatus = Mesibo.MESIBO_STATUS_CONNECTFAILURE;
      return false;
    }
  }

  bool get isStarted => _started;

  Mesibo? get mesibo => _mesibo;

  Future<bool> hasStoredToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyToken)?.isNotEmpty ?? false;
  }

  Future<bool> restoreSession() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(_keyToken);
    final address = prefs.getString(_keyAddress) ?? '';
    final uid = prefs.getInt(_keyUid) ?? 0;
    final appId = prefs.getString(_keyAppId);
    if (token == null || token.isEmpty) return false;
    try {
      return await init(token: token, address: address, uid: uid, appId: appId);
    } on PlatformException {
      return false;
    }
  }

  Future<void> logout() async {
    _started = false;
    _listenerImpl = null;
    if (!kIsWeb && _mesibo != null) {
      try {
        await _mesibo!.stop();
      } on PlatformException {
        // Trên web hoặc khi channel không tồn tại: bỏ qua, vẫn xóa session bên dưới.
      } catch (_) {}
    }
    _mesibo = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyToken);
    await prefs.remove(_keyAddress);
    await prefs.remove(_keyUid);
    await prefs.remove(_keyAppId);
  }

  Future<String?> getMyAddress() async {
    if (kIsWeb) return await getStoredAddress();
    try {
      final p = await _mesibo?.getSelfProfile();
      return p?.address;
    } on PlatformException {
      return await getStoredAddress();
    } catch (_) {
      return null;
    }
  }

  Future<String?> getStoredAddress() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyAddress);
  }

  Future<int?> getStoredUid() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_keyUid);
  }

  /// Lấy profile peer (để chat 1-1). peer = address (SĐT).
  Future<MesiboProfile?> getProfile(String? peer) async {
    if (peer == null || peer.isEmpty || kIsWeb) return null;
    try {
      final p = await _mesibo?.getProfile(peer, null);
      return p;
    } on PlatformException {
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Gửi tin nhắn text tới peer (address).
  Future<bool> sendMessage(String peerAddress, String text) async {
    if (peerAddress.isEmpty || text.isEmpty || kIsWeb) return false;
    try {
      final profile = await _mesibo?.getProfile(peerAddress, null);
      if (profile == null) return false;
      final msg = profile.newMessage();
      msg.message = text;
      msg.send();
      return true;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Peer có đang online không (từ profile).
  Future<bool> isPeerOnline(String? peerAddress) async {
    if (peerAddress == null || peerAddress.isEmpty || kIsWeb) return false;
    try {
      final p = await _mesibo?.getUserProfile(peerAddress);
      if (p == null) return false;
      return await p.isOnline();
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }
}

class _MesiboListenerImpl {
  _MesiboListenerImpl(this._service);

  final MesiboService _service;

  void Mesibo_onConnectionStatus(int status) {
    _service._notifyConnectionStatus(status);
  }

  void Mesibo_onMessage(MesiboMessage message) {
    _service._notifyMessage(message);
  }

  void Mesibo_onMessageStatus(MesiboMessage message) {
    _service._notifyMessageStatus(message);
  }
}
