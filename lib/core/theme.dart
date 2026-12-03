import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';

/// هوية التطبيق: ذهبي على خلفية بيضاء دافئة (حسب التصميم المعتمد).
class AppColors {
  static const fontFamily = 'Cairo';
  static const gold = Color(0xFFD4AF37);
  static const goldText = Color(0xFF8A6A00); // ذهبي أغمق للنصوص (تباين كافٍ)
  static const background = Color(0xFFFAF8F3);
  static const border = Color(0xFFE8E2D2);
  static const ink = Color(0xFF1F1B12);
  static const muted = Color(0xFF6B6454);
  static const ok = Color(0xFF1E7A4C);
  static const danger = Color(0xFFB3402E);

  // Dark Mode (SRS 6.1 & 6.2)
  static const darkBackground = Color(0xFF121212);
  static const darkSurface = Color(0xFF1E1E1E);
  static const darkBorder = Color(0xFF2E2A22);
  static const darkInk = Color(0xFFF8F9FA);
  static const darkMuted = Color(0xFFA8A295);
}

TextTheme _buildTextTheme(Color primary, Color secondary) {
  const features = [FontFeature.tabularFigures()];
  return TextTheme(
    displayLarge: TextStyle(
      fontFamily: AppColors.fontFamily,
      fontSize: 36,
      fontWeight: FontWeight.w800,
      color: primary,
      fontFeatures: features,
    ),
    headlineMedium: TextStyle(
      fontFamily: AppColors.fontFamily,
      fontSize: 24,
      fontWeight: FontWeight.w700,
      color: primary,
      fontFeatures: features,
    ),
    titleLarge: TextStyle(
      fontFamily: AppColors.fontFamily,
      fontSize: 20,
      fontWeight: FontWeight.w700,
      color: primary,
      fontFeatures: features,
    ),
    titleMedium: TextStyle(
      fontFamily: AppColors.fontFamily,
      fontSize: 16,
      fontWeight: FontWeight.w600,
      color: primary,
      fontFeatures: features,
    ),
    bodyLarge: TextStyle(
      fontFamily: AppColors.fontFamily,
      fontSize: 15,
      fontWeight: FontWeight.w500,
      height: 1.45,
      color: primary,
      fontFeatures: features,
    ),
    bodyMedium: TextStyle(
      fontFamily: AppColors.fontFamily,
      fontSize: 14,
      fontWeight: FontWeight.w400,
      height: 1.45,
      color: primary,
      fontFeatures: features,
    ),
    bodySmall: TextStyle(
      fontFamily: AppColors.fontFamily,
      fontSize: 12,
      fontWeight: FontWeight.w400,
      color: secondary,
      fontFeatures: features,
    ),
    labelLarge: TextStyle(
      fontFamily: AppColors.fontFamily,
      fontSize: 15,
      fontWeight: FontWeight.w700,
      color: primary,
      fontFeatures: features,
    ),
  );
}

ThemeData buildLightTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.gold,
    brightness: Brightness.light,
    primary: AppColors.gold,
    onPrimary: AppColors.ink,
    surface: Colors.white,
  );
  return ThemeData(
    useMaterial3: true,
    fontFamily: AppColors.fontFamily,
    textTheme: _buildTextTheme(AppColors.ink, AppColors.muted),
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.background,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.background,
      foregroundColor: AppColors.ink,
      elevation: 0,
      titleTextStyle: TextStyle(
        fontFamily: AppColors.fontFamily,
        fontSize: 22,
        fontWeight: FontWeight.w800,
        color: AppColors.ink,
      ),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.border),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(60),
        backgroundColor: AppColors.gold,
        foregroundColor: AppColors.ink,
        textStyle: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: Color(0xFFFFF8DC),
    ),
  );
}

/// الوضع الداكن المعتمد في SRS (خلفية #121212 وأزرار ذهبية #D4AF37).
ThemeData buildDarkTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.gold,
    brightness: Brightness.dark,
    primary: AppColors.gold,
    onPrimary: AppColors.ink,
    surface: AppColors.darkSurface,
  );
  return ThemeData(
    useMaterial3: true,
    fontFamily: AppColors.fontFamily,
    textTheme: _buildTextTheme(AppColors.darkInk, AppColors.darkMuted),
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.darkBackground,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.darkBackground,
      foregroundColor: AppColors.darkInk,
      elevation: 0,
      titleTextStyle: TextStyle(
        fontFamily: AppColors.fontFamily,
        fontSize: 22,
        fontWeight: FontWeight.w800,
        color: AppColors.darkInk,
      ),
    ),
    cardTheme: CardThemeData(
      color: AppColors.darkSurface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.darkBorder),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.darkSurface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.darkBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.darkBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.gold, width: 1.5),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(56),
        backgroundColor: AppColors.gold,
        foregroundColor: AppColors.ink,
        textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: AppColors.darkSurface,
      indicatorColor: Color(0x33D4AF37),
    ),
  );
}
