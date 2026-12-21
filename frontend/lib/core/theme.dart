import 'package:material_ui/material_ui.dart';

class AppColors {
  static const primary = Color(0xFF1565C0);
  static const sidebar = Color(0xFF0A2350);
  static const background = Color(0xFFF4F7FC);
  static const success = Color(0xFF2E7D32);
  static const warning = Color(0xFFEF8F00);
  static const danger = Color(0xFFC62828);
  static const info = Color(0xFF0288D1);
  static const muted = Color(0xFF66768F);
  static const yellow = Color(0xFFFFC72C);
  static const yellowSoft = Color(0xFFFFF4D1);
  static const blueSoft = Color(0xFFE8F1FD);
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.primary,
    primary: AppColors.primary,
    secondary: AppColors.yellow,
    onSecondary: const Color(0xFF0D2340),
    surface: Colors.white,
  );
  final base = ThemeData(colorScheme: scheme, useMaterial3: true, fontFamily: 'Roboto', scaffoldBackgroundColor: AppColors.background);
  return base.copyWith(
    appBarTheme: const AppBarTheme(backgroundColor: Colors.white, elevation: 0, scrolledUnderElevation: 1, foregroundColor: Color(0xFF14284A)),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xFFE1EAEB)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFFF8FAFB),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFD5DFE2)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFD5DFE2)),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    dialogTheme: DialogThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      backgroundColor: Colors.white,
    ),
    dataTableTheme: DataTableThemeData(
      headingTextStyle: const TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF4A5D65), fontSize: 13),
      headingRowColor: WidgetStateProperty.all(const Color(0xFFF4F7F8)),
      dataRowMinHeight: 48,
      dataRowMaxHeight: 60,
    ),
    tabBarTheme: const TabBarThemeData(
      dividerColor: Colors.transparent,
      labelStyle: TextStyle(fontWeight: FontWeight.w600),
    ),
    chipTheme: base.chipTheme.copyWith(side: BorderSide.none),
  );
}
