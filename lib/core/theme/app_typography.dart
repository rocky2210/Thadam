import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:thadam/core/settings/settings_manager.dart';

/// Thadam dynamic typography system
/// Supports customizable display and body fonts via Google Fonts.
class AppTypography {
  const AppTypography._();

  static double pageTitleSize(bool minimal) => minimal ? 21 : 22;

  static const List<String> availableDisplayFonts = [
    'Google Sans',
    'Cascadia Code',
    'JetBrains Mono',
    'Outfit',
    'Space Grotesk',
    'Poppins',
    'Orbitron',
    'Montserrat',
    'Fira Code',
    'Bebas Neue',
    'Inter',
  ];

  static const List<String> availableBodyFonts = [
    'Google Sans',
    'JetBrains Mono',
    'Cascadia Code',
    'Outfit',
    'Inter',
    'Poppins',
    'Roboto',
    'Plus Jakarta Sans',
    'Fira Code',
    'Nunito',
  ];

  static String get displayFamily => SettingsManager().displayFontFamily;
  static String get sansFamily => SettingsManager().bodyFontFamily;

  static TextStyle _fontByName(
    String familyName, {
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    double? letterSpacing,
    double? height,
    List<Shadow>? shadows,
    TextDecoration? decoration,
    TextStyle? textStyle,
  }) {
    final size = fontSize != null && fontSize >= 14 ? fontSize - .5 : fontSize;
    if (familyName == 'Google Sans') {
      final weight = fontWeight ?? textStyle?.fontWeight ?? FontWeight.w400;
      return (textStyle ?? const TextStyle()).copyWith(
        fontFamily: familyName,
        fontSize: size,
        fontWeight: weight,
        fontVariations: [FontVariation('wght', (weight.index + 1) * 100.0)],
        color: color,
        letterSpacing: letterSpacing,
        height: height,
        shadows: shadows,
        decoration: decoration,
      );
    }
    try {
      return GoogleFonts.getFont(
        familyName,
        color: color,
        fontSize: size,
        fontWeight: fontWeight,
        letterSpacing: letterSpacing,
        height: height,
        shadows: shadows,
        decoration: decoration,
        textStyle: textStyle,
      );
    } catch (_) {
      return TextStyle(
        fontFamily: familyName,
        color: color,
        fontSize: size,
        fontWeight: fontWeight,
        letterSpacing: letterSpacing,
        height: height,
        shadows: shadows,
        decoration: decoration,
      );
    }
  }

  /// Display typography for headers, titles, tab labels, chips.
  static TextStyle display({
    Color? color,
    double? fontSize,
    FontWeight fontWeight = FontWeight.w600,
    double? letterSpacing,
    double? height,
    List<Shadow>? shadows,
  }) {
    final tracking =
        letterSpacing ??
        (displayFamily == 'Google Sans'
            ? 0.0
            : (fontSize != null
                  ? (fontSize >= 20 ? 0.5 : fontSize * 0.06)
                  : null));
    return _fontByName(
      displayFamily,
      color: color,
      fontSize: fontSize,
      fontWeight: fontWeight,
      letterSpacing: tracking,
      height: height,
      shadows: shadows,
    );
  }

  /// Body / UI typography for descriptions, subtitles, list items.
  static TextStyle sans({
    Color? color,
    double? fontSize,
    FontWeight fontWeight = FontWeight.w400,
    double? letterSpacing,
    double? height,
    TextDecoration? decoration,
  }) {
    return _fontByName(
      sansFamily,
      color: color,
      fontSize: fontSize,
      fontWeight: fontWeight,
      letterSpacing: letterSpacing,
      height: height,
      decoration: decoration,
    );
  }

  /// Uppercase, letter-spaced label (e.g. "ANIME LIST", "TOP AIRING").
  static TextStyle monoLabel({
    Color? color,
    double fontSize = 11,
    FontWeight fontWeight = FontWeight.w500,
  }) {
    return display(
      color: color,
      fontSize: fontSize,
      fontWeight: fontWeight,
      letterSpacing: fontSize * 0.1,
      height: 1.2,
    );
  }

  /// Applies the dynamic two-font system to an existing [base] TextTheme.
  static TextTheme textTheme(TextTheme base) {
    TextTheme bodyTheme;
    if (sansFamily == 'Google Sans') {
      bodyTheme = base.apply(fontFamily: sansFamily);
    } else {
      try {
        bodyTheme = GoogleFonts.getTextTheme(sansFamily, base);
      } catch (_) {
        bodyTheme = base.apply(fontFamily: sansFamily);
      }
    }

    TextStyle? toDisplay(TextStyle? s) {
      if (s == null) return null;
      final size = s.fontSize ?? 16;
      return _fontByName(
        displayFamily,
        textStyle: s,
        fontWeight: FontWeight.w600,
        letterSpacing: displayFamily == 'Google Sans'
            ? 0
            : (size >= 20 ? 0.5 : size * 0.06),
      );
    }

    return bodyTheme.copyWith(
      displayLarge: toDisplay(base.displayLarge),
      displayMedium: toDisplay(base.displayMedium),
      displaySmall: toDisplay(base.displaySmall),
      headlineLarge: toDisplay(base.headlineLarge),
      headlineMedium: toDisplay(base.headlineMedium),
      headlineSmall: toDisplay(base.headlineSmall),
      titleLarge: toDisplay(base.titleLarge),
    );
  }
}
