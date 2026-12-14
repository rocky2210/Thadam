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
      _lightPalette = _lightPalette.copyWith(
        accent: accent,
        onAccent: foreground,
      );
    }
  }
}
