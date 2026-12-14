import 'package:flutter/material.dart';

/// Every colour the Thadam app paints with, as semantic tokens.
/// The accent is AniList blue-violet (#3DB4F2 light, #02A9FF dark).
@immutable
class ThadamPalette {
  final Brightness brightness;

  /// Page canvas.
  final Color background;

  /// Cards, sheets, dialogs.
  final Color surface;

  /// Inputs, chips, tracks, pressed rows.
  final Color surfaceRaised;

  /// Hairlines and outlines.
  final Color border;

  /// Primary accent (AniList brand colour).
  final Color accent;

  /// Ink on [accent] fills.
  final Color onAccent;

  /// Rating stars.
  final Color star;

  final Color success;
  final Color warning;
  final Color error;
  final Color info;

  final Color text;
  final Color textMuted;

  final Color shadow;
  final Color scrim;

  const ThadamPalette({
    required this.brightness,
    required this.background,
    required this.surface,
    required this.surfaceRaised,
    required this.border,
    required this.accent,
    required this.onAccent,
    required this.star,
    required this.success,
    required this.warning,
    required this.error,
    required this.info,
    required this.text,
    required this.textMuted,
    required this.shadow,
    required this.scrim,
  });

  bool get isDark => brightness == Brightness.dark;

  List<BoxShadow> get softShadow => [
    BoxShadow(color: shadow, blurRadius: 32, offset: const Offset(0, 8)),
  ];

  Color hoverOf(Color c, [double amount = 0.15]) =>
      Color.lerp(c, text, amount)!;

  Color get backgroundDeep => isDark
      ? Color.lerp(background, const Color(0xFF000000), 0.3)!
      : Color.lerp(background, text, 0.035)!;

  /// Colour for an AniList media list status.
  Color forStatus(String status) {
    switch (status.toUpperCase()) {
      case 'CURRENT':
      case 'REPEATING':
        return success;
      case 'COMPLETED':
        return text;
      case 'PAUSED':
        return warning;
      case 'DROPPED':
        return error;
      case 'PLANNING':
        return info;
      default:
        return textMuted;
    }
  }

  ThadamPalette copyWith({
    Brightness? brightness,
    Color? background,
    Color? surface,
    Color? surfaceRaised,
    Color? border,
    Color? accent,
    Color? onAccent,
    Color? star,
    Color? success,
    Color? warning,
    Color? error,
    Color? info,
    Color? text,
    Color? textMuted,
    Color? shadow,
    Color? scrim,
  }) {
    return ThadamPalette(
      brightness: brightness ?? this.brightness,
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceRaised: surfaceRaised ?? this.surfaceRaised,
      border: border ?? this.border,
      accent: accent ?? this.accent,
      onAccent: onAccent ?? this.onAccent,
      star: star ?? this.star,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      error: error ?? this.error,
      info: info ?? this.info,
      text: text ?? this.text,
      textMuted: textMuted ?? this.textMuted,
      shadow: shadow ?? this.shadow,
      scrim: scrim ?? this.scrim,
    );
  }

  static ThadamPalette lerp(ThadamPalette a, ThadamPalette b, double t) {
    Color l(Color x, Color y) => Color.lerp(x, y, t)!;
    return ThadamPalette(
      brightness: t < 0.5 ? a.brightness : b.brightness,
      background: l(a.background, b.background),
      surface: l(a.surface, b.surface),
      surfaceRaised: l(a.surfaceRaised, b.surfaceRaised),
      border: l(a.border, b.border),
      accent: l(a.accent, b.accent),
      onAccent: l(a.onAccent, b.onAccent),
      star: l(a.star, b.star),
      success: l(a.success, b.success),
      warning: l(a.warning, b.warning),
      error: l(a.error, b.error),
      info: l(a.info, b.info),
      text: l(a.text, b.text),
      textMuted: l(a.textMuted, b.textMuted),
      shadow: l(a.shadow, b.shadow),
      scrim: l(a.scrim, b.scrim),
    );
  }

  Map<String, Color> get tokens => {
    'background': background,
    'surface': surface,
    'surfaceRaised': surfaceRaised,
    'border': border,
    'accent': accent,
    'onAccent': onAccent,
    'star': star,
    'success': success,
    'warning': warning,
    'error': error,
    'info': info,
    'text': text,
    'textMuted': textMuted,
    'shadow': shadow,
    'scrim': scrim,
  };

  @override
  bool operator ==(Object other) =>
      other is ThadamPalette &&
      other.brightness == brightness &&
      _mapEquals(other.tokens, tokens);

  @override
  int get hashCode => Object.hash(brightness, Object.hashAll(tokens.values));

  static bool _mapEquals(Map<String, Color> a, Map<String, Color> b) {
    for (final k in a.keys) {
      if (a[k] != b[k]) return false;
    }
    return true;
  }
}
