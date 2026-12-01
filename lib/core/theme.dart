import 'package:flutter/material.dart';

/// Lumo palette, the same tokens as the landing (globals.css).
abstract final class LumoColors {
  static const background = Color(0xFFF8F4EF);
  static const ink = Color(0xFF17120F);
  static const muted = Color(0xFF72685F);
  static const surface = Color(0xFFFFFFFF);
  static const field = Color(0xFFF6F5F1);
  static const sand = Color(0xFFF1EBE3);
  static const brand = Color(0xFFDD5313);
  static const brandSoft = Color(0xFFFDE6D9);
  static const brandInk = Color(0xFF8C2F08);
  static const sun = Color(0xFFFFB547);
  static const warning = Color(0xFFFFF0D4);
  static const warningInk = Color(0xFF7A4A00);
  static const danger = Color(0xFFFDE2E1);
  static const dangerInk = Color(0xFF8A1C17);
  static const success = Color(0xFFE7F6EC);
  static const successInk = Color(0xFF14532D);
  static const ai = Color(0xFF7B5CFF);
  static const aiSoft = Color(0xFFEFEAFF);
  static const aiInk = Color(0xFF3D2B9E);
}

/// Same families as the landing: Inter for reading, Manrope for titles and big amounts.
/// Bundled in assets/fonts so they render offline from the first launch.
abstract final class LumoFonts {
  static const text = 'Inter';
  static const display = 'Manrope';
}

/// Big money figures (Ventas de hoy, Total a cobrar...).
TextStyle amountStyle(double size, {Color color = LumoColors.ink}) => TextStyle(
  fontFamily: LumoFonts.display,
  fontSize: size,
  fontWeight: FontWeight.w800,
  letterSpacing: -size * 0.03,
  height: 1.05,
  color: color,
  fontFeatures: tabular,
);

/// Tabular figures so amounts line up in lists.
const tabular = [FontFeature.tabularFigures()];

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: LumoColors.brand,
    primary: LumoColors.ink,
    onPrimary: Colors.white,
    secondary: LumoColors.brand,
    onSecondary: Colors.white,
    surface: LumoColors.background,
    onSurface: LumoColors.ink,
    error: LumoColors.dangerInk,
  );

  final base = ThemeData(useMaterial3: true, colorScheme: scheme, fontFamily: LumoFonts.text);

  // Standard mobile scale (body 14), Manrope only for titles and money.
  const display = TextStyle(fontFamily: LumoFonts.display, fontWeight: FontWeight.w800, color: LumoColors.ink);
  final text = base.textTheme
      .copyWith(
        displaySmall: display.copyWith(fontSize: 30, letterSpacing: -1, height: 1.1),
        headlineMedium: display.copyWith(fontSize: 26, letterSpacing: -0.8, height: 1.15),
        headlineSmall: display.copyWith(fontSize: 21, letterSpacing: -0.5, height: 1.2),
        titleLarge: display.copyWith(fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: -0.3, height: 1.25),
        titleMedium: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, height: 1.3),
        titleSmall: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, height: 1.3),
        bodyLarge: const TextStyle(fontSize: 16, height: 1.45),
        bodyMedium: const TextStyle(fontSize: 14, height: 1.45),
        bodySmall: const TextStyle(fontSize: 12, height: 1.4),
        labelLarge: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        labelMedium: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
        labelSmall: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
      )
      .apply(bodyColor: LumoColors.ink, displayColor: LumoColors.ink);

  return base.copyWith(
    scaffoldBackgroundColor: LumoColors.background,
    textTheme: text,
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {TargetPlatform.android: FadeForwardsPageTransitionsBuilder()},
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: LumoColors.background,
      foregroundColor: LumoColors.ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: LumoFonts.display,
        fontSize: 22,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.5,
        color: LumoColors.ink,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: LumoColors.surface,
      indicatorColor: LumoColors.brandSoft,
      surfaceTintColor: Colors.transparent,
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(color: s.contains(WidgetState.selected) ? LumoColors.brandInk : LumoColors.muted),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontSize: 14,
          fontWeight: s.contains(WidgetState.selected) ? FontWeight.w600 : FontWeight.w500,
          color: s.contains(WidgetState.selected) ? LumoColors.ink : LumoColors.muted,
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: LumoColors.ink,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(50),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontFamily: LumoFonts.text, fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: LumoColors.ink,
        minimumSize: const Size.fromHeight(46),
        shape: const StadiumBorder(),
        side: const BorderSide(color: Color(0x1F000000)),
        textStyle: const TextStyle(fontFamily: LumoFonts.text, fontSize: 14, fontWeight: FontWeight.w600),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      // White box with a soft edge: visible on the cream background without looking heavy.
      fillColor: LumoColors.surface,
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Color(0x1F000000)),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      labelStyle: const TextStyle(fontSize: 14, color: LumoColors.muted),
      hintStyle: const TextStyle(fontSize: 14, color: LumoColors.muted),
      helperStyle: const TextStyle(fontSize: 12, color: LumoColors.muted),
      errorStyle: const TextStyle(fontSize: 12),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: LumoColors.brand, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: LumoColors.dangerInk, width: 1.5),
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: LumoColors.ink,
      foregroundColor: Colors.white,
      shape: StadiumBorder(),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: LumoColors.background,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      contentTextStyle: TextStyle(fontFamily: LumoFonts.text, fontSize: 14, color: Colors.white),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: LumoColors.ink,
        minimumSize: const Size(44, 44),
        textStyle: const TextStyle(fontFamily: LumoFonts.text, fontSize: 14, fontWeight: FontWeight.w600),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        minimumSize: const Size.fromHeight(42),
        textStyle: const TextStyle(fontFamily: LumoFonts.text, fontSize: 14, fontWeight: FontWeight.w600),
        selectedBackgroundColor: LumoColors.ink,
        selectedForegroundColor: Colors.white,
      ),
    ),
    listTileTheme: const ListTileThemeData(
      titleTextStyle: TextStyle(
        fontFamily: LumoFonts.text,
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: LumoColors.ink,
      ),
      subtitleTextStyle: TextStyle(fontFamily: LumoFonts.text, fontSize: 13, color: LumoColors.muted),
      minVerticalPadding: 12,
    ),
    dialogTheme: const DialogThemeData(
      titleTextStyle: TextStyle(
        fontFamily: LumoFonts.display,
        fontSize: 19,
        fontWeight: FontWeight.w800,
        color: LumoColors.ink,
      ),
      contentTextStyle: TextStyle(fontFamily: LumoFonts.text, fontSize: 14, height: 1.45, color: LumoColors.ink),
    ),
    dividerTheme: const DividerThemeData(color: Color(0x0F000000), space: 1),
  );
}
