import 'package:material_ui/material_ui.dart';

/// نظام الألوان الموحد للتطبيق (فاتح + داكن) بتصميم محاسبي عصري نظيف.
class AppColors {
  static const fontFamily = 'IBMPlexSansArabic';

  // Primary Royal Blue Accent
  static const primary = Color(0xFF3B63F6);
  static const primaryDark = Color(0xFF2B50E0);
  static const primarySoftLight = Color(0xFFEEF2FF);
  static const primarySoftDark = Color(0xFF1C2541);

  // Semantic Accents (Gold kept for gold-specific highlights & compatibility)
  static const gold = Color(0xFFF59E0B);
  static const goldText = Color(0xFFB45309);
  static const ok = Color(0xFF16A34A);
  static const okDark = Color(0xFF22C55E);
  static const danger = Color(0xFFDC2626);
  static const dangerDark = Color(0xFFEF4444);
  static const onlineDot = Color(0xFF22C55E);

  // Light Mode Palette
  static const background = Color(0xFFF5F7FA);
  static const surface = Color(0xFFFFFFFF);
  static const recessedLight = Color(0xFFEEF1F6);
  static const border = Color(0xFFE5EAF2);
  static const ink = Color(0xFF111827);
  static const muted = Color(0xFF64748B);

  // Dark Mode Palette
  static const darkBackground = Color(0xFF0D1117);
  static const darkSurface = Color(0xFF161B26);
  static const darkRecessed = Color(0xFF10141D);
  static const darkBorder = Color(0xFF232A38);
  static const darkInk = Color(0xFFF8FAFC);
  static const darkMuted = Color(0xFF8B95A5);

  // Helpers
  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color cardBg(BuildContext context) =>
      isDark(context) ? darkSurface : surface;

  static Color recessedBg(BuildContext context) =>
      isDark(context) ? darkRecessed : recessedLight;

  static Color cardBorder(BuildContext context) =>
      isDark(context) ? darkBorder : border;

  static Color textPrimary(BuildContext context) =>
      isDark(context) ? darkInk : ink;

  static Color textMuted(BuildContext context) =>
      isDark(context) ? darkMuted : muted;

  static Color primarySoft(BuildContext context) =>
      isDark(context) ? primarySoftDark : primarySoftLight;

  static Color okColor(BuildContext context) =>
      isDark(context) ? okDark : ok;

  static Color dangerColor(BuildContext context) =>
      isDark(context) ? dangerDark : danger;
}

TextTheme _buildTextTheme(Color primary, Color secondary) {
  const features = [FontFeature.tabularFigures()];
  return TextTheme(
    displayLarge: TextStyle(
      fontFamily: AppColors.fontFamily,
      fontSize: 34,
      fontWeight: FontWeight.w800,
      color: primary,
      fontFeatures: features,
    ),
    headlineMedium: TextStyle(
      fontFamily: AppColors.fontFamily,
      fontSize: 22,
      fontWeight: FontWeight.w800,
      color: primary,
      fontFeatures: features,
    ),
    titleLarge: TextStyle(
      fontFamily: AppColors.fontFamily,
      fontSize: 19,
      fontWeight: FontWeight.w700,
      color: primary,
      fontFeatures: features,
    ),
    titleMedium: TextStyle(
      fontFamily: AppColors.fontFamily,
      fontSize: 16,
      fontWeight: FontWeight.w700,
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
      fontWeight: FontWeight.w500,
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
    seedColor: AppColors.primary,
    brightness: Brightness.light,
    primary: AppColors.primary,
    onPrimary: Colors.white,
    surface: AppColors.surface,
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
      scrolledUnderElevation: 0,
      centerTitle: true,
      titleTextStyle: TextStyle(
        fontFamily: AppColors.fontFamily,
        fontSize: 20,
        fontWeight: FontWeight.w800,
        color: AppColors.ink,
      ),
    ),
    cardTheme: CardThemeData(
      color: AppColors.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: AppColors.border),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      hintStyle: const TextStyle(color: AppColors.muted, fontSize: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        textStyle: const TextStyle(
          fontFamily: AppColors.fontFamily,
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        foregroundColor: AppColors.ink,
        side: const BorderSide(color: AppColors.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: AppColors.border,
      thickness: 1,
      space: 1,
    ),
  );
}

ThemeData buildDarkTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.primary,
    brightness: Brightness.dark,
    primary: AppColors.primary,
    onPrimary: Colors.white,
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
      scrolledUnderElevation: 0,
      centerTitle: true,
      titleTextStyle: TextStyle(
        fontFamily: AppColors.fontFamily,
        fontSize: 20,
        fontWeight: FontWeight.w800,
        color: AppColors.darkInk,
      ),
    ),
    cardTheme: CardThemeData(
      color: AppColors.darkSurface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: AppColors.darkBorder),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.darkRecessed,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      hintStyle: const TextStyle(color: AppColors.darkMuted, fontSize: 14),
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
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        textStyle: const TextStyle(
          fontFamily: AppColors.fontFamily,
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        foregroundColor: AppColors.darkInk,
        side: const BorderSide(color: AppColors.darkBorder),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.darkSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: AppColors.darkBorder),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.darkSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: AppColors.darkBorder,
      thickness: 1,
      space: 1,
    ),
  );
}
