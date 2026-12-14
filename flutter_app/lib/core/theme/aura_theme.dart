import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AuraColors {
  // Deep Roasted Espresso & Warm Crema Gold Palette (1:1 with Web Preview)
  static const darkCanvas = Color(0xFF140B07);
  static const darkSurface = Color(0xFF1F120C);
  static const darkElevated = Color(0xFF28170F);
  static const darkBento = Color(0xFF190E09);

  static const lightCanvas = Color(0xFFF8F3EC);
  static const lightSurface = Color(0xFFFFFDF9);
  static const lightBento = Color(0xFFF3EAE0);
  static const lightMuted = Color(0xFFEFE6DA);

  static const amberGold = Color(0xFFD89652);
  static const sageAccent = Color(0xFFD89652); // Alias for compatibility
  static const caramelAccent = Color(0xFFE4B278);
  static const warmRoast = Color(0xFFB96D2C);

  static const darkInk = Color(0xFF1B0F0A);
  static const lightInk = Color(0xFFFAF3EA);
  static const mutedLightText = Color(0xFF6F5849);
  static const warmMutedText = Color(0xFFB8A290);
}

class AuraTheme {
  static ThemeData get darkTheme => dark();
  static ThemeData get lightTheme => light();

  static ThemeData dark() {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AuraColors.darkCanvas,
      colorScheme: const ColorScheme.dark(
        primary: AuraColors.amberGold,
        secondary: AuraColors.caramelAccent,
        surface: AuraColors.darkSurface,
        onPrimary: AuraColors.darkCanvas,
        onSurface: AuraColors.lightInk,
      ),
      textTheme: GoogleFonts.manropeTextTheme(base.textTheme).apply(
        bodyColor: AuraColors.lightInk,
        displayColor: AuraColors.lightInk,
      ).copyWith(
        headlineLarge: GoogleFonts.playfairDisplay(
          fontSize: 34,
          fontWeight: FontWeight.w600,
          color: AuraColors.lightInk,
          height: 1.08,
        ),
        headlineMedium: GoogleFonts.playfairDisplay(
          fontSize: 26,
          fontWeight: FontWeight.w600,
          color: AuraColors.lightInk,
          height: 1.15,
        ),
        titleLarge: GoogleFonts.playfairDisplay(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: AuraColors.lightInk,
        ),
      ),
      cardTheme: CardThemeData(
        color: AuraColors.darkSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: AuraColors.caramelAccent.withValues(alpha: 0.14)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AuraColors.darkElevated,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: AuraColors.caramelAccent.withValues(alpha: 0.18)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: AuraColors.caramelAccent.withValues(alpha: 0.18)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: AuraColors.amberGold, width: 1.5),
        ),
      ),
    );
  }

  static ThemeData light() {
    final base = ThemeData.light(useMaterial3: true);
    return base.copyWith(
      brightness: Brightness.light,
      scaffoldBackgroundColor: AuraColors.lightCanvas,
      colorScheme: const ColorScheme.light(
        primary: AuraColors.warmRoast,
        secondary: AuraColors.amberGold,
        surface: AuraColors.lightSurface,
        onPrimary: AuraColors.lightInk,
        onSurface: AuraColors.darkInk,
      ),
      textTheme: GoogleFonts.manropeTextTheme(base.textTheme).apply(
        bodyColor: AuraColors.darkInk,
        displayColor: AuraColors.darkInk,
      ).copyWith(
        headlineLarge: GoogleFonts.playfairDisplay(
          fontSize: 34,
          fontWeight: FontWeight.w600,
          color: AuraColors.darkInk,
          height: 1.08,
        ),
        headlineMedium: GoogleFonts.playfairDisplay(
          fontSize: 26,
          fontWeight: FontWeight.w600,
          color: AuraColors.darkInk,
          height: 1.15,
        ),
        titleLarge: GoogleFonts.playfairDisplay(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: AuraColors.darkInk,
        ),
      ),
      cardTheme: CardThemeData(
        color: AuraColors.lightSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: AuraColors.darkInk.withValues(alpha: 0.08)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AuraColors.lightSurface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: AuraColors.darkInk.withValues(alpha: 0.12)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: AuraColors.darkInk.withValues(alpha: 0.12)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: AuraColors.warmRoast, width: 1.5),
        ),
      ),
    );
  }
}
