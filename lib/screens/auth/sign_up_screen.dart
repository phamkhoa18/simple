import 'package:flutter/material.dart';
import 'package:country_code_picker/country_code_picker.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../theme/app_theme.dart';
import '../../utils/toast.dart';
import '../../utils/phone_utils.dart';
import 'otp_screen.dart';

/// Trang Đăng ký - tập trung số điện thoại, mã quốc gia, checkbox điều khoản.
class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _phoneController = TextEditingController();
  String _countryCode = '+84';
  String _countryDialCode = '84';
  bool _agreedToTerms = false;
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  void _onContinue() {
    if (!_agreedToTerms) {
      showToast(context, 'Vui lòng đồng ý với điều khoản sử dụng');
      return;
    }
    if (_formKey.currentState?.validate() ?? false) {
      final localNumber = _phoneController.text.trim();
      final phoneForApi = normalizePhoneForApi(
        countryDialCode: _countryDialCode,
        localNumber: localNumber,
      );
      if (phoneForApi.length < 10) {
        showToast(context, 'Số điện thoại không hợp lệ');
        return;
      }
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (context) => OtpScreen(
            phoneNumber: '$_countryCode $localNumber',
            countryCode: _countryCode,
            phoneForApi: phoneForApi,
          ),
        ),
      );
    } else {
      showToast(context, 'Vui lòng kiểm tra lại thông tin');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(height: 24),
                  _buildHeader(),
                  const SizedBox(height: 48),
                  _buildPhoneInput(),
                  const SizedBox(height: 24),
                  _buildTermsCheckbox(),
                  const SizedBox(height: 32),
                  _buildContinueButton(),
                  const SizedBox(height: 24),
                  _buildLoginPrompt(),
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static const String _logoPath = 'assets/images/logo.png';

  Widget _buildLogo() {
    return Image.asset(
      _logoPath,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => const Text('🐷', style: TextStyle(fontSize: 48)),
    );
  }

  Widget _buildHeader() {
    return Column(
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 140, maxWidth: 200),
          child: _buildLogo(),
        ),
        const SizedBox(height: 20),
        Text(
          'Tạo tài khoản mới',
          style: GoogleFonts.quicksand(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF333333),
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildPhoneInput() {
    return Container(
      decoration: AppTheme.phoneInputDecoration(),
      padding: const EdgeInsets.only(left: 4, right: 12, top: 4, bottom: 4),
      child: Row(
        children: [
          CountryCodePicker(
            onChanged: (CountryCode code) {
              setState(() {
                _countryCode = code.dialCode ?? '+84';
                _countryDialCode = code.dialCode?.replaceFirst('+', '') ?? '84';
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
            dialogBackgroundColor: AppTheme.surface,
            barrierColor: Colors.black54,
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
                hintText: 'Nhập số điện thoại của bạn',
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
                if (v.trim().length < 9) return 'Số điện thoại không hợp lệ';
                return null;
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTermsCheckbox() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          height: 24,
          width: 24,
          child: Checkbox(
            value: _agreedToTerms,
            onChanged: (v) => setState(() => _agreedToTerms = v ?? false),
            activeColor: AppTheme.primaryDark,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppTheme.radiusInput),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: GestureDetector(
            onTap: () => setState(() => _agreedToTerms = !_agreedToTerms),
            child: Text(
              'Tôi đồng ý với điều khoản sử dụng',
              style: GoogleFonts.nunito(
                fontSize: 14,
                color: const Color(0xFF666666),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildContinueButton() {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: _onContinue,
        style: ElevatedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 18),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTheme.radiusButton),
          ),
        ),
        child: const Text('Tiếp tục'),
      ),
    );
  }

  Widget _buildLoginPrompt() {
    return TextButton(
      onPressed: () {
        Navigator.of(context).pushReplacementNamed('/login');
      },
      child: Text(
        'Đã có tài khoản? Đăng nhập',
        style: GoogleFonts.quicksand(
          fontSize: 14,
          color: AppTheme.primaryDark,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
