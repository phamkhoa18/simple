import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../theme/app_theme.dart';
import '../../utils/toast.dart';
import '../../services/auth_api_service.dart';
import '../../services/mesibo_service.dart';
import '../home/main_shell.dart';
import 'login_screen.dart';

/// Trang thiết lập hồ sơ – Tên hiển thị, nút Bắt đầu. Gọi register(phone, otp, password, name) để tạo tài khoản.
class ProfileSetupScreen extends StatefulWidget {
  const ProfileSetupScreen({super.key, required this.phone, required this.password});

  final String phone;
  final String password;

  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
  final _nameController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _pickImage() {
    showToast(context, 'Chọn ảnh (có thể thêm image_picker sau)');
  }

  Future<void> _onStart() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      showToast(context, 'Vui lòng kiểm tra lại thông tin');
      return;
    }
    setState(() => _isLoading = true);
    try {
      final result = await AuthApiService.instance.register(
        phone: widget.phone,
        otp: '111111',
        password: widget.password,
        name: _nameController.text.trim(),
      );
      if (!mounted) return;
      if (result.success) {
        await MesiboService.instance.init(
          token: result.token,
          address: result.address,
          uid: result.uid,
          appId: result.appId,
        );
        if (!mounted) return;
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => const MainShell()),
          (route) => false,
        );
      } else {
        final isPhoneExists = result.error == 'PHONE_EXISTS';
        final message = isPhoneExists
            ? 'Tài khoản đã tồn tại. Vui lòng đăng nhập.'
            : (result.message ?? 'Đăng ký thất bại');
        showToast(context, message);
        if (isPhoneExists) {
          Future.delayed(const Duration(milliseconds: 400), () {
            if (!mounted) return;
            Navigator.of(context).pushAndRemoveUntil(
              MaterialPageRoute(builder: (context) => const LoginScreen()),
              (route) => false,
            );
          });
        }
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Color(0xFF333333)),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _buildAvatarPicker(),
                  const SizedBox(height: 32),
                  Text(
                    'Thiết lập hồ sơ',
                    style: GoogleFonts.quicksand(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF333333),
                    ),
                  ),
                  const SizedBox(height: 24),
                  _buildNameInput(),
                  const SizedBox(height: 32),
                  _buildStartButton(),
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAvatarPicker() {
    return GestureDetector(
      onTap: _pickImage,
      child: Container(
        width: 120,
        height: 120,
        decoration: BoxDecoration(
          color: AppTheme.primary.withValues(alpha: 0.3),
          shape: BoxShape.circle,
          border: Border.all(color: AppTheme.primary, width: 3),
          boxShadow: AppTheme.softShadow,
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            const Text('🐷', style: TextStyle(fontSize: 56)),
            Positioned(
              right: 4,
              bottom: 4,
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppTheme.primaryDark,
                  shape: BoxShape.circle,
                  boxShadow: AppTheme.softShadow,
                ),
                child: const Icon(Icons.camera_alt, color: Colors.white, size: 20),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNameInput() {
    return TextFormField(
      controller: _nameController,
      decoration: InputDecoration(
        hintText: 'Tên hiển thị (Nickname)',
        prefixIcon: const Icon(Icons.person_outline, color: AppTheme.primary),
      ),
      validator: (v) {
        if (v == null || v.trim().isEmpty) return 'Vui lòng nhập tên hiển thị';
        if (v.trim().length < 2) return 'Tên quá ngắn';
        return null;
      },
    );
  }

  Widget _buildStartButton() {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: _isLoading ? null : _onStart,
        style: ElevatedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 18),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTheme.radiusButton),
          ),
        ),
        child: _isLoading
            ? const SizedBox(
                height: 22,
                width: 22,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
              )
            : const Text('Bắt đầu ngay'),
      ),
    );
  }
}
