import 'package:flutter/material.dart';
import 'package:country_code_picker/country_code_picker.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../theme/app_theme.dart';
import '../../utils/toast.dart';
import '../../utils/phone_utils.dart';
import '../../services/auth_api_service.dart';
import 'login_screen.dart';

/// Trang quên mật khẩu – SĐT + OTP 111111 + mật khẩu mới + nhập lại.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _otpController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  String _countryDialCode = '84';
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _isLoading = false;

  static const int _minLength = 6;
  static final RegExp _hasLetter = RegExp(r'[A-Za-z]');
  static final RegExp _hasNumber = RegExp(r'\d');

  @override
  void dispose() {
    _phoneController.dispose();
    _otpController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  String? _validatePassword(String? value) {
    final s = (value ?? '').trim();
    if (s.isEmpty) return 'Vui lòng nhập mật khẩu mới';
    if (s.length < _minLength) return 'Mật khẩu tối thiểu $_minLength ký tự';
    if (!_hasLetter.hasMatch(s)) return 'Mật khẩu cần có ít nhất một chữ';
    if (!_hasNumber.hasMatch(s)) return 'Mật khẩu cần có ít nhất một số';
    return null;
  }

  String? _validateConfirm(String? value) {
    final s = (value ?? '').trim();
    if (s.isEmpty) return 'Vui lòng nhập lại mật khẩu';
    if (s != _passwordController.text.trim()) return 'Mật khẩu nhập lại không khớp';
    return null;
  }

  Future<void> _onReset() async {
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
    setState(() => _isLoading = true);
    try {
      final result = await AuthApiService.instance.resetPassword(
        phone: phone,
        otp: _otpController.text.trim(),
        newPassword: _passwordController.text.trim(),
      );
      if (!mounted) return;
      if (result.success) {
        showToast(context, result.message ?? 'Đặt lại mật khẩu thành công');
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => const LoginScreen()),
          (route) => false,
        );
      } else {
        showToast(context, result.message ?? 'Đặt lại mật khẩu thất bại');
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
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Quên mật khẩu',
                    style: GoogleFonts.quicksand(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF333333),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Nhập SĐT đã đăng ký và mã OTP (mặc định: 111111), sau đó đặt mật khẩu mới.',
                    style: GoogleFonts.nunito(
                      fontSize: 14,
                      color: const Color(0xFF666666),
                    ),
                  ),
                  const SizedBox(height: 32),
                  _buildPhoneInput(),
                  const SizedBox(height: 20),
                  TextFormField(
                    controller: _otpController,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    decoration: const InputDecoration(
                      hintText: 'Mã OTP (mặc định: 111111)',
                      prefixIcon: Icon(Icons.sms_outlined, color: AppTheme.primary),
                      counterText: '',
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return 'Vui lòng nhập mã OTP';
                      if (v.trim() != '111111') return 'Mã OTP không đúng. Mã mặc định: 111111';
                      return null;
                    },
                  ),
                  const SizedBox(height: 20),
                  TextFormField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    decoration: InputDecoration(
                      hintText: 'Mật khẩu mới',
                      prefixIcon: const Icon(Icons.lock_outline, color: AppTheme.primary),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                          color: const Color(0xFF888888),
                        ),
                        onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                      ),
                    ),
                    validator: _validatePassword,
                  ),
                  const SizedBox(height: 20),
                  TextFormField(
                    controller: _confirmController,
                    obscureText: _obscureConfirm,
                    decoration: InputDecoration(
                      hintText: 'Nhập lại mật khẩu mới',
                      prefixIcon: const Icon(Icons.lock_outline, color: AppTheme.primary),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureConfirm ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                          color: const Color(0xFF888888),
                        ),
                        onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
                      ),
                    ),
                    validator: _validateConfirm,
                  ),
                  const SizedBox(height: 32),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _onReset,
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
                          : const Text('Đặt lại mật khẩu'),
                    ),
                  ),
                  const SizedBox(height: 24),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(
                      'Quay lại đăng nhập',
                      style: GoogleFonts.quicksand(
                        fontSize: 14,
                        color: AppTheme.primaryDark,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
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
            onChanged: (c) {
              setState(() {
                _countryDialCode = c.dialCode?.replaceFirst('+', '') ?? '84';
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
                hintStyle: GoogleFonts.nunito(fontSize: 15, color: const Color(0xFF999999)),
              ),
              style: GoogleFonts.nunito(fontSize: 15, color: const Color(0xFF333333)),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'Vui lòng nhập số điện thoại';
                if (v.trim().length < 9) return 'Số điện thoại không hợp lệ';
                return null;
              },
            ),
          ),
        ],
      ),
    );
  }
}
