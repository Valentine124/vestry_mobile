import 'package:flutter/material.dart';

abstract final class VestryColors {
  static const forest = Color(0xFF2563EB);
  static const forestDark = Color(0xFF1D4ED8);
  static const mint = Color(0xFFEAF1FF);
  static const canvas = Color(0xFFF6F7F9);
  static const ink = Color(0xFF131927);
  static const muted = Color(0xFF667386);
  static const line = Color(0xFFE1E6ED);
  static const amber = Color(0xFF9B6818);
  static const amberWash = Color(0xFFFFF4DD);
  static const red = Color(0xFFB3443C);
  static const redWash = Color(0xFFFCEBE8);
}

abstract final class VestryTheme {
  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: VestryColors.forest,
      brightness: Brightness.light,
      surface: Colors.white,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme.copyWith(primary: VestryColors.forest),
      scaffoldBackgroundColor: VestryColors.canvas,
      fontFamily: 'Roboto',
      appBarTheme: const AppBarTheme(
        backgroundColor: VestryColors.canvas,
        foregroundColor: VestryColors.ink,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: VestryColors.ink,
          fontSize: 21,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: VestryColors.line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: VestryColors.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: VestryColors.forest, width: 1.5),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        indicatorColor: Colors.transparent,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 11,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
