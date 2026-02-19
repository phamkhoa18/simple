import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import '../../config/api_config.dart';
import '../../theme/app_theme.dart';
import '../../utils/toast.dart';
import '../../services/mesibo_service.dart';
import '../../services/user_profile_service.dart';
import '../../services/local_cache_service.dart';
import '../auth/login_screen.dart';

/// Cài đặt – Header gradient hồng trên mờ dần xuống dưới; profile trên gradient; hai card trắng đè mép (UX như ảnh mẫu).
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const double _radius = 12.0;
  static const double _avatarSize = 72.0;

  static const Color _cPink = AppTheme.primaryAccent;
  static const Color _cBlue = Color(0xFF5C9EED);
  static const Color _cAmber = Color(0xFFE8A84A);
  static const Color _cTeal = Color(0xFF4DB6AC);
  static const Color _cPurple = Color(0xFF9C7ED6);
  static const Color _cGrey = Color(0xFF78909C);
  static const Color _logoutRed = Color(0xFFD32F2F);

  final TextEditingController _nameController = TextEditingController(text: 'Người dùng');
  final TextEditingController _statusController = TextEditingController(text: '');
  final TextEditingController _idController = TextEditingController(text: '');

  /// Chỉ lưu đường dẫn ảnh (URL/path từ server), không lưu file.
  String _avatarImagePath = '';
  String? _currentAddress;
  bool _profileLoading = true;
  bool _notificationsEnabled = true;
  bool _soundEnabled = true;
  bool _showOnlineStatus = true;
  bool _readReceipts = true;
  bool _verified = true;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final address = await MesiboService.instance.getStoredAddress();
    if (address == null || address.isEmpty) {
      setState(() => _profileLoading = false);
      return;
    }
    _currentAddress = address;
    final profile = await UserProfileService.instance.getProfile(address);
    if (!mounted) return;
    setState(() {
      if (profile != null) {
        _nameController.text = profile.name.isNotEmpty ? profile.name : 'Người dùng';
        _statusController.text = profile.status;
        _idController.text = profile.phone.isNotEmpty ? profile.phone : address;
        _avatarImagePath = profile.image;
      } else {
        _idController.text = address;
      }
      _profileLoading = false;
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _statusController.dispose();
    _idController.dispose();
    super.dispose();
  }

  static const double _headerContentHeight = 200.0;

  Widget _buildAvatarPlaceholder() {
    return Center(
      child: Text(
        _nameController.text.isNotEmpty ? _nameController.text[0].toUpperCase() : '?',
        style: GoogleFonts.quicksand(
          fontSize: 28,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Column(
        children: [
          _buildGradientHeader(context),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _loadProfile,
              color: AppTheme.primaryAccent,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
                child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Transform.translate(
                    offset: const Offset(0, -28),
                    child: _buildFeatureCards(),
                  ),
                  const SizedBox(height: 20),
                  _buildSectionHeader('Tài khoản'),
                  _buildCard([
                    _buildEditRow('Tên hiển thị', _nameController.text, Icons.person_outline_rounded, _showEditName, _cPink, hint: 'Chạm để thay đổi'),
                    _buildEditRow('Trạng thái', _statusController.text, Icons.edit_note_rounded, _showEditStatus, _cTeal, hint: 'Thêm câu trích dẫn...'),
                    _buildEditRow('Số điện thoại', _idController.text, Icons.phone_outlined, null, _cBlue),
                    _buildEditRow('Kết nối Mesibo', MesiboService.instance.isConnectionOnline ? 'Đang hoạt động' : 'Offline', Icons.cloud_done_outlined, null, MesiboService.instance.isConnectionOnline ? const Color(0xFF4CAF50) : _cGrey),
                  ]),
                  const SizedBox(height: 20),
                  _buildSectionHeader('Thông báo & Âm thanh'),
                  _buildCard([
                    _buildSwitchRow('Thông báo', _notificationsEnabled, Icons.notifications_outlined, (v) => setState(() => _notificationsEnabled = v), _cBlue),
                    _buildSwitchRow('Âm thanh', _soundEnabled, Icons.volume_up_outlined, (v) => setState(() => _soundEnabled = v), _cAmber),
                  ]),
                  const SizedBox(height: 20),
                  _buildSectionHeader('Quyền riêng tư'),
                  _buildCard([
                    _buildSwitchRow('Hiển thị trạng thái online', _showOnlineStatus, Icons.visibility_outlined, (v) => setState(() => _showOnlineStatus = v), _cTeal),
                    _buildSwitchRow('Đã xem (read receipt)', _readReceipts, Icons.done_all_outlined, (v) => setState(() => _readReceipts = v), _cPurple),
                    _buildTapRow('Chặn', Icons.block_outlined, () => showToast(context, 'Danh sách chặn'), _cGrey),
                  ]),
                  const SizedBox(height: 20),
                  _buildSectionHeader('Khác', showSeeMore: true, onSeeMore: () => showToast(context, 'Xem thêm')),
                  _buildCard([
                    _buildTapRow('Giao diện', Icons.palette_outlined, () => showToast(context, 'Giao diện'), _cPurple, subtext: 'Chủ đề, ngôn ngữ'),
                    _buildTapRow('Trợ giúp', Icons.help_outline_rounded, () => showToast(context, 'Trợ giúp'), _cBlue),
                    _buildTapRow('Giới thiệu', Icons.info_outline_rounded, () => showToast(context, 'Simple Messenger'), _cTeal),
                    _buildTapRow('Điều khoản & Chính sách', Icons.description_outlined, () => showToast(context, 'Điều khoản'), _cGrey),
                  ]),
                  const SizedBox(height: 24),
                  _buildLogoutButton(),
                ],
              ),
            ),
            ),
          ),
        ],
      ),
    );
  }

  /// Header gradient: hồng đậm trên → mờ dần xuống dưới; profile (avatar, tên, SĐT, Đã xác thực, edit) trên nền gradient.
  Widget _buildGradientHeader(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    final totalHeight = _headerContentHeight + top;

    return Container(
      height: totalHeight,
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppTheme.primaryDark,
            AppTheme.primaryAccent,
            AppTheme.primary,
            AppTheme.primary.withValues(alpha: 0.5),
            AppTheme.background,
          ],
          stops: const [0.0, 0.35, 0.65, 0.85, 1.0],
        ),
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(24),
          bottomRight: Radius.circular(24),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back_ios_rounded, color: Colors.white, size: 20),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  Expanded(
                    child: Text(
                      'Cài đặt',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.quicksand(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    GestureDetector(
                      onTap: _pickAvatar,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            width: _avatarSize,
                            height: _avatarSize,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.35),
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white.withValues(alpha: 0.6), width: 2),
                            ),
                            child: ClipOval(
                              child: _profileLoading
                                  ? const Center(child: CircularProgressIndicator(color: Colors.white))
                                  : (_avatarImagePath.isNotEmpty && !kIsWeb
                                      ? Image.network(
                                          ApiConfig.profileImageUrl(_avatarImagePath),
                                          fit: BoxFit.cover,
                                          width: _avatarSize,
                                          height: _avatarSize,
                                          errorBuilder: (_, __, ___) => _buildAvatarPlaceholder(),
                                        )
                                      : _buildAvatarPlaceholder()),
                            ),
                          ),
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: Container(
                              width: 26,
                              height: 26,
                              decoration: BoxDecoration(
                                color: AppTheme.primaryAccent,
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white, width: 2),
                              ),
                              child: const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 13),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  _nameController.text,
                                  style: GoogleFonts.quicksand(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (_verified)
                                Padding(
                                  padding: const EdgeInsets.only(left: 6),
                                  child: Icon(Icons.verified_rounded, size: 20, color: Colors.green.shade200),
                                ),
                              const Spacer(),
                              IconButton(
                                icon: const Icon(Icons.edit_rounded, color: Colors.white, size: 22),
                                onPressed: _showEditName,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _idController.text,
                            style: GoogleFonts.nunito(fontSize: 14, color: Colors.white.withValues(alpha: 0.95)),
                          ),
                          const SizedBox(height: 10),
                          Material(
                            color: _verified ? Colors.green.withValues(alpha: 0.85) : Colors.white.withValues(alpha: 0.3),
                            borderRadius: BorderRadius.circular(20),
                            child: InkWell(
                              onTap: () => showToast(context, _verified ? 'Đã xác thực' : 'Xác thực tài khoản'),
                              borderRadius: BorderRadius.circular(20),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                child: Text(
                                  _verified ? 'Đã xác thực' : 'Chưa xác thực',
                                  style: GoogleFonts.quicksand(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: _verified ? Colors.white : Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Tiêu đề section: chữ đậm đen; có thể thêm "Xem thêm" màu hồng bên phải (kiểu ảnh mẫu).
  Widget _buildSectionHeader(String title, {bool showSeeMore = false, VoidCallback? onSeeMore}) {
    return Padding(
      padding: const EdgeInsets.only(left: 2, bottom: 10),
      child: Row(
        children: [
          Text(
            title,
            style: GoogleFonts.quicksand(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF1A1A1A),
            ),
          ),
          const Spacer(),
          if (showSeeMore && onSeeMore != null)
            GestureDetector(
              onTap: onSeeMore,
              child: Text(
                'Xem thêm',
                style: GoogleFonts.quicksand(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.primaryAccent,
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Hai card nhanh dưới profile (kiểu Quản lý mã / Ưu đãi trong ảnh mẫu).
  Widget _buildFeatureCards() {
    return Row(
      children: [
        Expanded(
          child: _buildFeatureCard(
            title: 'Quản lý mã',
            subtext: 'Mã QR, mã giới thiệu',
            icon: Icons.qr_code_2_rounded,
            color: _cBlue,
            onTap: () => showToast(context, 'Quản lý mã'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildFeatureCard(
            title: 'Ưu đãi',
            subtext: 'Quà tặng, ưu đãi',
            icon: Icons.card_giftcard_rounded,
            color: _cPink,
            onTap: () => showToast(context, 'Ưu đãi'),
          ),
        ),
      ],
    );
  }

  Widget _buildFeatureCard({
    required String title,
    required String subtext,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(_radius),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(_radius),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(_radius),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, size: 20, color: color),
                  ),
                  const Spacer(),
                  Icon(Icons.chevron_right_rounded, size: 18, color: const Color(0xFFCCCCCC)),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                title,
                style: GoogleFonts.quicksand(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF1A1A1A),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtext,
                style: GoogleFonts.nunito(fontSize: 12, color: const Color(0xFF888888)),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickAvatar() async {
    if (_currentAddress == null || _currentAddress!.isEmpty) {
      showToast(context, 'Vui lòng đăng nhập trước');
      return;
    }
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(_radius)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 12,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFE0E0E0),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              _sheetOption(Icons.photo_library_outlined, 'Chọn từ thư viện', () => Navigator.pop(ctx, ImageSource.gallery)),
              _sheetOption(Icons.camera_alt_outlined, 'Chụp ảnh', () => Navigator.pop(ctx, ImageSource.camera)),
            ],
          ),
        ),
      ),
    );
    if (source == null || !mounted) return;
    try {
      final picker = ImagePicker();
      final xFile = await picker.pickImage(source: source, maxWidth: 400, maxHeight: 400, imageQuality: 85);
      if (xFile == null || !mounted) return;
      final file = File(xFile.path);
      final pathFromServer = await UserProfileService.instance.uploadAvatar(file);
      if (!mounted) return;
      if (pathFromServer == null || pathFromServer.isEmpty) {
        showToast(context, 'Tải ảnh lên thất bại');
        return;
      }
      final ok = await UserProfileService.instance.updateProfile(
        address: _currentAddress!,
        image: pathFromServer,
      );
      if (!mounted) return;
      if (ok) {
        setState(() => _avatarImagePath = pathFromServer);
        showToast(context, 'Đã đổi ảnh đại diện');
      } else {
        showToast(context, 'Cập nhật ảnh thất bại');
      }
    } catch (e) {
      if (mounted) showToast(context, 'Không thể chọn ảnh');
    }
  }

  Widget _sheetOption(IconData icon, String label, VoidCallback onTap) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(_radius),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          child: Row(
            children: [
              Icon(icon, size: 22, color: AppTheme.primaryAccent),
              const SizedBox(width: 14),
              Text(
                label,
                style: GoogleFonts.quicksand(fontSize: 15, fontWeight: FontWeight.w500, color: const Color(0xFF333333)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showEditName() {
    if (_currentAddress == null || _currentAddress!.isEmpty) {
      showToast(context, 'Vui lòng đăng nhập trước');
      return;
    }
    final c = TextEditingController(text: _nameController.text);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(_radius)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 12,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Chỉnh sửa tên hiển thị',
                  style: GoogleFonts.quicksand(fontSize: 18, fontWeight: FontWeight.w700, color: const Color(0xFF1A1A1A)),
                ),
                const SizedBox(height: 8),
                Text(
                  'Tên sẽ hiển thị với bạn bè và trong cuộc trò chuyện.',
                  style: GoogleFonts.nunito(fontSize: 13, color: const Color(0xFF888888)),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: c,
                  autofocus: true,
                  maxLength: 50,
                  style: GoogleFonts.quicksand(fontSize: 16, fontWeight: FontWeight.w600, color: const Color(0xFF333333)),
                  decoration: InputDecoration(
                    hintText: 'Nhập tên hiển thị',
                    filled: true,
                    fillColor: AppTheme.background,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(_radius),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    counterText: '',
                  ),
                  validator: (v) {
                    final s = (v ?? '').trim();
                    if (s.isEmpty) return 'Vui lòng nhập tên';
                    if (s.length < 2) return 'Tên tối thiểu 2 ký tự';
                    return null;
                  },
                ),
                const SizedBox(height: 20),
                SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    onPressed: () async {
                      final name = c.text.trim();
                      if (name.length < 2) {
                        showToast(context, 'Tên tối thiểu 2 ký tự');
                        return;
                      }
                      final ok = await UserProfileService.instance.updateProfile(
                        address: _currentAddress!,
                        name: name,
                      );
                      if (!context.mounted) return;
                      if (ok) {
                        setState(() => _nameController.text = name);
                        Navigator.pop(ctx);
                        showToast(context, 'Đã lưu tên');
                      } else {
                        showToast(context, 'Cập nhật tên thất bại');
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryDark,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(_radius)),
                    ),
                    child: Text('Lưu', style: GoogleFonts.quicksand(fontSize: 15, fontWeight: FontWeight.w600)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showEditStatus() {
    if (_currentAddress == null || _currentAddress!.isEmpty) {
      showToast(context, 'Vui lòng đăng nhập trước');
      return;
    }
    final c = TextEditingController(text: _statusController.text);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(_radius)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 12,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Chỉnh sửa trạng thái',
                  style: GoogleFonts.quicksand(fontSize: 18, fontWeight: FontWeight.w700, color: const Color(0xFF1A1A1A)),
                ),
                const SizedBox(height: 8),
                Text(
                  'Câu trích dẫn hoặc trạng thái hiển thị với bạn bè (để trống nếu muốn xóa).',
                  style: GoogleFonts.nunito(fontSize: 13, color: const Color(0xFF888888)),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: c,
                  autofocus: true,
                  maxLength: 100,
                  maxLines: 2,
                  style: GoogleFonts.nunito(fontSize: 15, color: const Color(0xFF333333)),
                  decoration: InputDecoration(
                    hintText: 'Ví dụ: Đang bận, Đi làm...',
                    filled: true,
                    fillColor: AppTheme.background,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(_radius),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    onPressed: () async {
                      final status = c.text.trim();
                      final ok = await UserProfileService.instance.updateProfile(
                        address: _currentAddress!,
                        status: status,
                      );
                      if (!context.mounted) return;
                      if (ok) {
                        setState(() => _statusController.text = status);
                        Navigator.pop(ctx);
                        showToast(context, status.isEmpty ? 'Đã xóa trạng thái' : 'Đã lưu trạng thái');
                      } else {
                        showToast(context, 'Cập nhật thất bại');
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryDark,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(_radius)),
                    ),
                    child: Text('Lưu', style: GoogleFonts.quicksand(fontSize: 15, fontWeight: FontWeight.w600)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCard(List<Widget> children) {
    final list = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      list.add(children[i]);
      if (i < children.length - 1) {
        list.add(const Divider(height: 1, indent: 62, endIndent: 14, color: Color(0xFFEEEEEE)));
      }
    }
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(_radius),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(children: list),
    );
  }

  Widget _iconWrap(IconData icon, Color color, {double size = 20}) {
    return Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, size: size, color: color),
    );
  }

  Widget _buildEditRow(String label, String value, IconData icon, VoidCallback? onTap, Color iconColor, {String? hint}) {
    final canEdit = onTap != null;
    final showHint = value.isEmpty && hint != null;
    final subtitle = showHint ? hint as String : value;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: canEdit ? onTap : null,
        borderRadius: BorderRadius.circular(_radius),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              _iconWrap(icon, iconColor),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: GoogleFonts.quicksand(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF1A1A1A),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: GoogleFonts.nunito(
                        fontSize: 12,
                        color: showHint ? const Color(0xFFAAAAAA) : const Color(0xFF888888),
                        fontStyle: showHint ? FontStyle.italic : null,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (canEdit)
                Icon(Icons.chevron_right_rounded, size: 20, color: const Color(0xFFCCCCCC)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSwitchRow(String label, bool value, IconData icon, ValueChanged<bool> onChanged, Color iconColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          _iconWrap(icon, iconColor),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              label,
              style: GoogleFonts.quicksand(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF1A1A1A),
              ),
            ),
          ),
          Transform.scale(
            scale: 0.82,
            alignment: Alignment.centerRight,
            child: Switch(
              value: value,
              onChanged: onChanged,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              activeTrackColor: AppTheme.primaryAccent,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTapRow(String label, IconData icon, VoidCallback onTap, Color iconColor, {String? subtext}) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(_radius),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              _iconWrap(icon, iconColor, size: 20),
              const SizedBox(width: 14),
              Expanded(
                child: subtext != null
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            label,
                            style: GoogleFonts.quicksand(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF1A1A1A),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            subtext,
                            style: GoogleFonts.nunito(fontSize: 12, color: const Color(0xFF888888)),
                          ),
                        ],
                      )
                    : Text(
                        label,
                        style: GoogleFonts.quicksand(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: const Color(0xFF1A1A1A),
                        ),
                      ),
              ),
              Icon(Icons.chevron_right_rounded, size: 20, color: const Color(0xFFCCCCCC)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLogoutButton() {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(_radius),
      child: InkWell(
        onTap: () async {
          await LocalCacheService.instance.clearAll();
          await MesiboService.instance.logout();
          if (!context.mounted) return;
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (context) => const LoginScreen()),
            (route) => false,
          );
        },
        borderRadius: BorderRadius.circular(_radius),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: _logoutRed.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(_radius),
            border: Border.all(color: _logoutRed.withValues(alpha: 0.4), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.logout_rounded, size: 18, color: _logoutRed),
              const SizedBox(width: 8),
              Text(
                'Đăng xuất',
                style: GoogleFonts.quicksand(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: _logoutRed,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
