import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';

/// Header trang dùng chung: một màu hồng (primaryAccent), title trắng, nút back & actions.
/// Dùng cho Cài đặt, Bạn bè, v.v. – đồng bộ theme app.
class AppPageHeader extends StatelessWidget implements PreferredSizeWidget {
  AppPageHeader({
    super.key,
    required this.title,
    this.leading,
    this.actions,
    this.showBackButton = true,
    this.onBackPressed,
  });

  final String title;
  final Widget? leading;
  final List<Widget>? actions;
  final bool showBackButton;
  final VoidCallback? onBackPressed;

  /// Chỉ một dải hồng nhỏ: status + title + back (kiểu Tài khoản/Zalopay).
  static const double _barHeight = 44.0;
  static const double _bottomRadius = 20.0;

  @override
  Size get preferredSize => const Size.fromHeight(_barHeight + _bottomRadius);

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    final totalHeight = _barHeight + top;

    return Container(
      height: totalHeight,
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppTheme.primaryAccent,
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(_bottomRadius),
          bottomRight: Radius.circular(_bottomRadius),
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primaryAccent.withValues(alpha: 0.18),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 0),
          child: Row(
            children: [
              if (showBackButton)
                leading ??
                    IconButton(
                      icon: const Icon(Icons.arrow_back_ios_rounded, color: Colors.white, size: 18),
                      onPressed: () => onBackPressed ?? Navigator.of(context).pop(),
                    )
              else
                const SizedBox(width: 40),
              Expanded(
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.quicksand(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
              if (actions != null && actions!.isNotEmpty)
                Row(mainAxisSize: MainAxisSize.min, children: actions!)
              else if (showBackButton)
                const SizedBox(width: 40),
            ],
          ),
        ),
      ),
    );
  }
}
