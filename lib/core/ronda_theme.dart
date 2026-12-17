import 'package:flutter/material.dart';

import 'app_colors.dart';

ThemeData rondaTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: rrGreen).copyWith(
    primary: rrGreen,
    onPrimary: Colors.white,
    primaryContainer: rrMint,
    onPrimaryContainer: rrDeepGreen,
    secondary: rrDeepGreen,
    secondaryContainer: rrMint,
    onSecondaryContainer: rrDeepGreen,
    surface: Colors.white,
    onSurface: rrInk,
    onSurfaceVariant: rrMuted,
    surfaceTint: Colors.transparent,
    outline: const Color(0xFFAFCAC0),
    outlineVariant: const Color(0xFFDCEAE3),
  );
  final base = ThemeData(useMaterial3: true, colorScheme: scheme);
  const line = Color(0xFFDDEAE4);
  final field = OutlineInputBorder(
    borderRadius: BorderRadius.circular(16),
    borderSide: const BorderSide(color: line),
  );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
  const buttonText = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w700,
    letterSpacing: 0,
  );
  return base.copyWith(
    scaffoldBackgroundColor: rrCanvas,
    textTheme: base.textTheme
        .apply(bodyColor: rrInk, displayColor: rrInk)
        .copyWith(
          titleLarge: const TextStyle(
            color: rrInk,
            fontSize: 22,
            fontWeight: FontWeight.w800,
            letterSpacing: -.55,
          ),
          titleMedium: const TextStyle(
            color: rrInk,
            fontSize: 16,
            fontWeight: FontWeight.w700,
            letterSpacing: -.25,
          ),
          bodyMedium: const TextStyle(color: rrInk, fontSize: 14, height: 1.35),
        ),
    appBarTheme: const AppBarTheme(
      backgroundColor: rrCanvas,
      foregroundColor: rrInk,
      titleSpacing: 18,
      scrolledUnderElevation: 0,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontSize: 21,
        fontWeight: FontWeight.w800,
        color: rrInk,
        letterSpacing: -.55,
      ),
    ),
    dividerTheme: const DividerThemeData(color: line, thickness: 1),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: line),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.white,
      showDragHandle: false,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      dragHandleColor: Color(0xFFBCD6C9),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: rrInk,
      contentTextStyle: const TextStyle(
        color: Colors.white,
        fontSize: 14,
        height: 1.35,
      ),
      actionTextColor: rrMint,
      shape: shape,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: field,
      enabledBorder: field,
      focusedBorder: field.copyWith(
        borderSide: const BorderSide(color: rrGreen, width: 1.6),
      ),
      hintStyle: const TextStyle(
        color: rrMuted,
        fontSize: 14,
        fontWeight: FontWeight.w400,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(shape: shape, textStyle: buttonText),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: shape,
        textStyle: buttonText,
        side: const BorderSide(color: Color(0xFFC4DED2)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(textStyle: buttonText),
    ),
    chipTheme: const ChipThemeData(
      backgroundColor: Colors.white,
      selectedColor: rrMint,
      side: BorderSide(color: line),
      shape: StadiumBorder(),
      labelStyle: TextStyle(
        color: rrDeepGreen,
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}
