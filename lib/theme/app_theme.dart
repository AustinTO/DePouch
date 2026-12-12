import 'package:flutter/material.dart';

class AppTheme {
  static const Color bg = Color(0xFF0A0F14);
  static const Color surface = Color(0xFF131B22);
  static const Color surfaceElevated = Color(0xFF1A242E);
  static const Color border = Color(0xFF25323F);
  static const Color mint = Color(0xFF2EE59D);
  static const Color mintDim = Color(0x222EE59D);
  static const Color coral = Color(0xFFFF6B6B);
  static const Color amber = Color(0xFFFFB84D);
  static const Color textPrimary = Color(0xFFF3F7FA);
  static const Color textSecondary = Color(0xFF93A3B3);

  static ThemeData get dark {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: bg,
      colorScheme: const ColorScheme.dark(
        primary: mint,
        secondary: mint,
        surface: surface,
        error: coral,
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: border, width: 1),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: bg,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: mint,
          foregroundColor: const Color(0xFF06120D),
          minimumSize: const Size(double.infinity, 54),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      useMaterial3: true,
    );
  }
}
