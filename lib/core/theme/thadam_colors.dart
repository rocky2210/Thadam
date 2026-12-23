import 'package:flutter/material.dart';
import 'package:thadam/core/theme/palette/thadam_palette.dart';

/// [ThemeExtension] that exposes the active [ThadamPalette] to the widget tree
/// via `context.thadamColors`.
class ThadamColors extends ThemeExtension<ThadamColors> {
  final ThadamPalette palette;

  final bool minimal;
  const ThadamColors(this.palette, {this.minimal = false});

  // Shorthand getters — mirror every field of ThadamPalette.
  Color get background => palette.background;
  Color get surface => palette.surface;
  Color get surfaceRaised => palette.surfaceRaised;
  Color get border => palette.border;
  Color get accent => palette.accent;
  Color get onAccent => palette.onAccent;
  Color get star => palette.star;
  Color get success => palette.success;
  Color get warning => palette.warning;
  Color get error => palette.error;
  Color get info => palette.info;
  Color get text => palette.text;
  Color get textMuted => palette.textMuted;
  Color get shadow => palette.shadow;
  Color get scrim => palette.scrim;
  Color get backgroundDeep => palette.backgroundDeep;
  List<BoxShadow> get softShadow => minimal ? const [] : palette.softShadow;
  bool get isDark => palette.isDark;

  Color forStatus(String status) => palette.forStatus(status);

  Color selectedControlFill(Color color) => Color.alphaBlend(
    color.withValues(alpha: isDark ? .20 : .14),
    surfaceRaised,
  );

  Color selectedControlInk(Color color) =>
      Color.lerp(color, text, isDark ? .10 : .38)!;

  @override
  ThadamColors copyWith({ThadamPalette? palette}) =>
      ThadamColors(palette ?? this.palette, minimal: minimal);

  @override
  ThadamColors lerp(ThadamColors? other, double t) {
    if (other == null) return this;
    return ThadamColors(
      ThadamPalette.lerp(palette, other.palette, t),
      minimal: other.minimal,
    );
  }
}

extension ThadamColorsContext on BuildContext {
  AnimationStyle? get thadamAnimationStyle =>
      thadamColors.minimal ? AnimationStyle.noAnimation : null;

  ThadamColors get thadamColors => Theme.of(this).extension<ThadamColors>()!;
}
