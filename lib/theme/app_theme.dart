import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Thông số thiết kế chung: Pink Pastel, White, Light Grey, bo góc 25–30px, Soft UI.
class AppTheme {
  AppTheme._();

  // Màu chủ đạo
  static const Color primary = Color(0xFFE8A0BF); // Pink Pastel
  static const Color primaryDark = Color(0xFFD87A9E); // Hồng đậm cho nút
  static const Color background = Color(0xFFFFF5F8); // Trắng hồng nhạt
  static const Color surface = Colors.white;
  static const Color secondary = Color(0xFFE0E0E0); // Light Grey

  static const double radiusButton = 30.0;
  /// Dùng chung cho mọi ô nhập, card, avatar: 12px.
  static const double radiusInput = 12.0;
  /// Badge tin nhắn chưa đọc: 6px.
  static const double radiusBadge = 6.0;
  /// Hồng đậm cho badge, accent (theo ảnh mẫu).
  static const Color primaryAccent = Color(0xFFFF6B9D);

  static List<BoxShadow> get softShadow => [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.06),
          blurRadius: 12,
          offset: const Offset(0, 4),
        ),
      ];

  static BoxDecoration inputDecoration({bool focused = false}) => BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(radiusInput),
        border: Border.all(
          color: focused ? primary : secondary,
          width: focused ? 2 : 1,
        ),
        boxShadow: softShadow,
      );

  /// Ô nhập SĐT: không border, bo góc đồng bộ với radiusInput.
  static BoxDecoration phoneInputDecoration({bool focused = false}) => BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(radiusInput),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      );

  static BoxDecoration buttonDecoration() => BoxDecoration(
        color: primaryDark,
        borderRadius: BorderRadius.circular(radiusButton),
        boxShadow: softShadow,
      );

  static ThemeData get lightTheme => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.light(
          primary: primary,
          primaryContainer: primaryDark,
          surface: surface,
          onPrimary: Colors.white,
          onSurface: const Color(0xFF333333),
          outline: secondary,
        ),
        scaffoldBackgroundColor: background,
        textTheme: GoogleFonts.quicksandTextTheme(
          ThemeData.light().textTheme,
        ).copyWith(
          headlineMedium: GoogleFonts.quicksand(
            fontWeight: FontWeight.w700,
            color: const Color(0xFF333333),
          ),
          titleMedium: GoogleFonts.quicksand(
            fontWeight: FontWeight.w600,
            color: const Color(0xFF555555),
          ),
          bodyMedium: GoogleFonts.nunito(
            color: const Color(0xFF666666),
          ),
          labelLarge: GoogleFonts.quicksand(
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: primaryDark,
            foregroundColor: Colors.white,
            elevation: 0,
            shadowColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(radiusButton),
            ),
            padding: const EdgeInsets.symmetric(vertical: 16),
            textStyle: GoogleFonts.quicksand(
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: surface,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(radiusInput),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(radiusInput),
            borderSide: const BorderSide(color: secondary),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(radiusInput),
            borderSide: const BorderSide(color: primary, width: 2),
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          hintStyle: GoogleFonts.nunito(color: Colors.grey),
        ),
        checkboxTheme: CheckboxThemeData(
          fillColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return primaryDark;
            return Colors.transparent;
          }),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusInput),
          ),
        ),
      );
}
