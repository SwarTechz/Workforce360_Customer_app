import 'package:flutter/material.dart';

class AppTheme {
  // Brand colors
  static const Color brandYellow = Color(0xFFE4BF42);
  static const Color brandBlack = Color(0xFF212121);
  static const Color brandWhite = Color(0xFFFFFFFF);
  static const Color brandGrey = Color(0xFF757575);

  // Light theme
  static final ThemeData lightTheme = ThemeData(
    brightness: Brightness.light,
    primaryColor: brandYellow,
    scaffoldBackgroundColor: brandWhite,
    appBarTheme: const AppBarTheme(
      backgroundColor: brandYellow,
      foregroundColor: brandBlack,
      elevation: 0,
    ),
    colorScheme: ColorScheme.light(
      primary: brandYellow,
      secondary: brandBlack,
      onPrimary: brandBlack,
      onSecondary: brandWhite,
      surface: brandWhite,
      onSurface: brandBlack,
    ),
    buttonTheme: const ButtonThemeData(buttonColor: brandYellow),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(),
      focusedBorder: OutlineInputBorder(
        borderSide: BorderSide(color: brandYellow),
      ),
    ),
  );

  // Dark theme
  static final ThemeData darkTheme = ThemeData(
    brightness: Brightness.dark,
    primaryColor: brandYellow,
    scaffoldBackgroundColor: brandBlack,
    appBarTheme: const AppBarTheme(
      backgroundColor: brandBlack,
      foregroundColor: brandYellow,
      elevation: 0,
    ),
    colorScheme: ColorScheme.dark(
      primary: brandYellow,
      secondary: brandGrey,
      onPrimary: brandBlack,
      onSecondary: brandYellow,
      surface: brandBlack,
      onSurface: brandWhite,
    ),
    buttonTheme: const ButtonThemeData(buttonColor: brandYellow),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(),
      focusedBorder: OutlineInputBorder(
        borderSide: BorderSide(color: brandYellow),
      ),
    ),
  );
}


