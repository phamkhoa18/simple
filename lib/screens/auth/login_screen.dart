import 'package:flutter/material.dart';
import 'package:country_code_picker/country_code_picker.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../theme/app_theme.dart';
import '../../utils/toast.dart';
import '../../utils/phone_utils.dart';
import '../../services/auth_api_service.dart';
import '../../services/mesibo_service.dart';
import '../../services/user_profile_service.dart';
import '../../services/local_cache_service.dart';
import '../home/main_shell.dart';
import 'forgot_password_screen.dart';
import 'sign_up_screen.dart';

/// Trang Đăng nhập - SĐT, lựa chọn OTP/Mật khẩu, Social Login (Google/Apple).
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  final _formKey = GlobalKey<FormState>();
  String _countryDialCode = '84';

  @override
  void dispose() {
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _onLogin() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      showToast(context, 'Vui lòng kiểm tra lại thông tin');
      return;
    }
    final phone = normalizePhoneForApi(
      countryDialCode: _countryDialCode,
      localNumber: _phoneController.text.trim(),
    );
    if (phone.length < 10) {
      showToast(context, 'Số điện thoại không hợp lệ');
      return;
    }
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => const Center(
        child: Card(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(color: AppTheme.primaryAccent),
                SizedBox(height: 16),
                Text('Đang đăng nhập...', style: TextStyle(color: Color(0xFF333333))),
              ],
            ),
          ),
        ),
      ),
    );
    try {
      final password = _passwordController.text.trim();
      if (password.isEmpty) {
        if (mounted) {
          Navigator.of(context).pop();
          showToast(context, 'Vui lòng nhập mật khẩu');
        }
        return;
      }
      final result = await AuthApiService.instance.login(
        phone: phone,
        password: password,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      if (!result.success) {
        showToast(context, result.message ?? 'Đăng nhập thất bại');
        return;
      }
      final ok = await MesiboService.instance.init(
        token: result.token,
        address: result.address,
        uid: result.uid,
        appId: result.appId,
      );
      if (!mounted) return;
      if (!ok) {
        showToast(context, 'Đã đăng nhập nhưng khởi tạo Mesibo lỗi. Vẫn vào app.');
      }
      final profile = await UserProfileService.instance.getProfile(result.address);
      await LocalCacheService.instance.setCurrentUser(
        CachedUser(
          phone: result.address,
          name: profile?.name ?? '',
          image: profile?.image ?? '',
          status: profile?.status ?? '',
        ),
      );
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (context) => const MainShell()),
        (route) => false,
      );
    } catch (e) {
      if (mounted) {
        Navigator.of(context).pop();
        showToast(context, 'Lỗi kết nối. Kiểm tra backend hoặc mạng.');
      }
    }
  }

  void _onSocialLogin(String provider) {
    showToast(context, 'Đăng nhập bằng $provider (demo)');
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
                  Text(
                    'Đăng nhập',
                    style: GoogleFonts.quicksand(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF333333),
                    ),
                  ),
                  const SizedBox(height: 40),
                  _buildPhoneInput(),
                  const SizedBox(height: 20),
                  _buildPasswordInput(),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (context) => const ForgotPasswordScreen()),
                      ),
                      child: Text(
                        'Quên mật khẩu?',
                        style: GoogleFonts.quicksand(
                          fontSize: 14,
                          color: AppTheme.primaryDark,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  _buildLoginButton(),
                  const SizedBox(height: 40),
                  _buildDivider(),
                  const SizedBox(height: 24),
                  _buildSocialLogin(),
                  const SizedBox(height: 32),
                  _buildSignUpPrompt(),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPhoneInput() {
    return Container(
      decoration: AppTheme.phoneInputDecoration(),
      padding: const EdgeInsets.only(left: 4, right: 12, top: 4, bottom: 4),
      child: Row(
        children: [
          CountryCodePicker(
            onChanged: (CountryCode c) {
              setState(() {
                _countryDialCode = (c.dialCode ?? '+84').replaceFirst('+', '');
              });
            },
            initialSelection: 'VN',
            showCountryOnly: false,
            showOnlyCountryWhenClosed: false,
            favorite: const ['+84', 'VN'],
            padding: EdgeInsets.zero,
            textStyle: GoogleFonts.nunito(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: const Color(0xFF333333),
            ),
          ),
          Container(
            width: 1,
            height: 24,
            margin: const EdgeInsets.only(right: 8),
            color: AppTheme.secondary,
          ),
          Expanded(
            child: TextFormField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                hintText: 'Số điện thoại đã đăng ký',
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                focusedErrorBorder: InputBorder.none,
                filled: false,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
                hintStyle: GoogleFonts.nunito(
                  fontSize: 15,
                  color: const Color(0xFF999999),
                ),
              ),
              style: GoogleFonts.nunito(fontSize: 15, color: const Color(0xFF333333)),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'Vui lòng nhập số điện thoại';
                return null;
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPasswordInput() {
    return TextFormField(
      controller: _passwordController,
      obscureText: _obscurePassword,
      decoration: InputDecoration(
        hintText: 'Mật khẩu',
        prefixIcon: const Icon(Icons.lock_outline, color: AppTheme.primary),
        suffixIcon: IconButton(
          icon: Icon(
            _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
            color: const Color(0xFF888888),
          ),
          onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
        ),
      ),
      validator: (v) {
        if (v == null || v.isEmpty) return 'Vui lòng nhập mật khẩu';
        return null;
      },
    );
  }

  Widget _buildLoginButton() {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: _onLogin,
        style: ElevatedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 18),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTheme.radiusButton),
          ),
        ),
        child: const Text('Đăng nhập'),
      ),
    );
  }

  Widget _buildDivider() {
    return Row(
      children: [
        Expanded(child: Divider(color: AppTheme.secondary)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'hoặc',
            style: GoogleFonts.nunito(color: const Color(0xFF999999), fontSize: 14),
          ),
        ),
        Expanded(child: Divider(color: AppTheme.secondary)),
      ],
    );
  }

  Widget _buildSocialLogin() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _socialButton(
          icon: Icons.g_mobiledata_rounded,
          label: 'Google',
          onTap: () => _onSocialLogin('Google'),
        ),
        const SizedBox(width: 24),
        _socialButton(
          icon: Icons.apple,
          label: 'Apple',
          onTap: () => _onSocialLogin('Apple'),
        ),
      ],
    );
  }

  Widget _socialButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Material(
      color: AppTheme.surface,
      borderRadius: BorderRadius.circular(AppTheme.radiusInput),
      elevation: 0,
      shadowColor: Colors.black.withValues(alpha: 0.06),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTheme.radiusInput),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTheme.radiusInput),
            boxShadow: AppTheme.softShadow,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 28, color: const Color(0xFF333333)),
              const SizedBox(width: 10),
              Text(
                label,
                style: GoogleFonts.quicksand(
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF333333),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSignUpPrompt() {
    return TextButton(
      onPressed: () => Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (context) => const SignUpScreen()),
        (route) => false,
      ),
      child: Text(
        'Chưa có tài khoản? Đăng ký',
        style: GoogleFonts.quicksand(
          fontSize: 14,
          color: AppTheme.primaryDark,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
