import 'package:flutter/material.dart';

class AppTheme {
  // Temă Luminoasă (Modern Bookstore / Cozy Light)
  static final ThemeData lightTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    colorScheme: ColorScheme.fromSeed(
      seedColor: Colors.indigo,
      brightness: Brightness.light,
      primary: Colors.indigo.shade700,
      onPrimary: Colors.white,
      secondary: Colors.amber.shade700,
      onSecondary: Colors.black87,
      surface: const Color(0xFFFDFBF7),
      onSurface: Colors.black87,
    ),
    scaffoldBackgroundColor: const Color(0xFFF9F6F0),
    appBarTheme: const AppBarTheme(
      backgroundColor: Color(0xFFFDFBF7),
      foregroundColor: Colors.black87,
      elevation: 0,
      centerTitle: true,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
      ),
    ),
    chipTheme: const ChipThemeData(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(10)),
      ),
    ),
  );

  // Temă Întunecată (Midnight Reading / Cozy Dark Mode)
  static final ThemeData darkTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: ColorScheme.fromSeed(
      seedColor: Colors.indigo,
      brightness: Brightness.dark,
      primary: Colors.indigo.shade300,
      onPrimary: Colors.black87,
      secondary: Colors.amber.shade400,
      onSecondary: Colors.black87,
      surface: const Color(0xFF1E1E22),
      onSurface: const Color(0xFFE4E1DB),
    ),
    scaffoldBackgroundColor: const Color(0xFF141416),
    appBarTheme: AppBarTheme(
      backgroundColor: Color(0xFF1E1E22),
      foregroundColor:Colors.black87,
      elevation: 0,
      centerTitle: true,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
      ),
    ),
    chipTheme: const ChipThemeData(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(10)),
      ),
    ),
  );
}