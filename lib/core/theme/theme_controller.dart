import 'package:flutter/material.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/core/settings/settings_enums.dart';
import 'package:thadam/core/theme/palette/thadam_palette.dart';
import 'package:thadam/core/theme/presets/thadam_presets.dart';

/// Listens to [SettingsManager] and derives the active [ThadamPalette] pair
/// (one for light, one for dark) and the [ThemeMode].
class ThemeController extends ChangeNotifier {
  static final ThemeController _instance = ThemeController._internal();
  factory ThemeController() => _instance;
  ThemeController._internal() {
    SettingsManager().addListener(_onSettingsChanged);
    _update();
  }

  late ThadamPalette _lightPalette;
  late ThadamPalette _darkPalette;

  ThadamPalette get lightPalette => _lightPalette;
  ThadamPalette get darkPalette => _darkPalette;

  /// The currently visible palette (depends on system mode + setting).
  ThadamPalette get current {
    switch (SettingsManager().themeMode) {
      case AppThemeMode.light:
        return _lightPalette;
      case AppThemeMode.dark:
        return _darkPalette;
      case AppThemeMode.system:
        // Best guess before a BuildContext is available.
        return _darkPalette;
    }
  }

  ThemeMode get materialThemeMode {
    switch (SettingsManager().themeMode) {
      case AppThemeMode.light:
        return ThemeMode.light;
      case AppThemeMode.dark:
        return ThemeMode.dark;
      case AppThemeMode.system:
        return ThemeMode.system;
    }
  }

  void _onSettingsChanged() {
    _update();
    notifyListeners();
  }

  void _update() {
    final s = SettingsManager();
    _darkPalette = ThadamPresets.darkById(s.darkThemeId);
    _lightPalette = ThadamPresets.lightById(s.lightThemeId);

    // Apply accent override if set.
    final accentArgb = s.accentOverride;
    if (accentArgb != 0) {
      final accent = Color(accentArgb);
      final foreground = accent.computeLuminance() > .179
          ? Colors.black
          : Colors.white;
      _darkPalette = _darkPalette.copyWith(
        accent: accent,
        onAccent: foreground,
      );
      // Pale yellow works on charcoal but needs a darker shade on light surfaces.
      final yellow = accentArgb == ThadamPresets.pastelYellow;
      _lightPalette = _lightPalette.copyWith(
        accent: yellow ? const Color(0xFF826300) : accent,
        onAccent: yellow ? Colors.white : foreground,
      );
    }
    if (s.minimalDesign) {
      _darkPalette = _readable(_darkPalette);
      _lightPalette = _readable(_lightPalette);
    }
  }

  // Muted labels and accent text appear directly on both the page and its controls.
  ThadamPalette _readable(ThadamPalette palette) {
    final backdrop = palette.surface.computeLuminance();
    Color adjust(Color color, double minimum) {
      for (var i = 0; i <= 20; i++) {
        final candidate = Color.lerp(color, palette.text, i / 20)!;
        final value = candidate.computeLuminance();
        final ratio = (value + .05) / (backdrop + .05);
        if (ratio >= minimum || ratio <= 1 / minimum) return candidate;
      }
      return palette.text;
    }

    final accent = adjust(palette.accent, 4.5);
    return palette.copyWith(
      textMuted: adjust(palette.textMuted, 4.5),
      border: adjust(palette.border, 1.6),
      accent: accent,
      onAccent: accent.computeLuminance() > .179 ? Colors.black : Colors.white,
    );
  }
}
