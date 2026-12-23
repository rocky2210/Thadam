import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:thadam/features/settings/widgets/settings_picker.dart';
import 'package:thadam/core/settings/settings_enums.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/theme/app_typography.dart';
import 'package:thadam/core/theme/presets/thadam_presets.dart';
import 'package:thadam/features/settings/widgets/settings_tile.dart';

class AppearanceSettingsScreen extends StatelessWidget {
  const AppearanceSettingsScreen({super.key});

  static const _accents = <String, int>{
    'Theme default': 0,
    'Sky blue': 0xFF3DB4F2,
    'Iris': 0xFF987DFF,
    'Rose': 0xFFF284AD,
    'Jade': 0xFF36BE93,
    'Amber': 0xFFE6AA4B,
    'Coral': 0xFFF48067,
    'Periwinkle': 0xFF6488F6,
    'Monochrome': 0xFF00ACB6,
    'Orange': 0xFFFE7117,
    'Blue': 0xFF288CFE,
    'Purple': 0xFF956EFF,
    'Green': 0xFF01B880,
    'Red': 0xFFFF6072,
    'Pink': 0xFFFF49A5,
    'Cyan': 0xFF00A8C3,
    'Pastel yellow': ThadamPresets.pastelYellow,
    'Yellow': 0xFFC89A00,
    'Teal': 0xFF00B3A0,
    'Black & White': 0xFFFFFFFF,
    'Bright Rose': 0xFFFF6371,
    'Indigo': 0xFF737DFF,
    'Violet': 0xFF6C4FB9,
    'Magenta': 0xFFE100FC,
    'Bright Coral': 0xFFFF6958,
    'Lime': 0xFF75B600,
  };

  @override
  Widget build(BuildContext context) {
    final settings = SettingsManager();
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final colors = context.thadamColors;
        final dark = ThadamPresets.allDark.firstWhere(
          (p) => p.id == settings.darkThemeId,
          orElse: () => ThadamPresets.allDark.first,
        );
        final light = ThadamPresets.allLight.firstWhere(
          (p) => p.id == settings.lightThemeId,
          orElse: () => ThadamPresets.allLight.first,
        );
        final accentName = _accents.entries.where(
          (e) => e.value == settings.accentOverride,
        );
        return Scaffold(
          backgroundColor: colors.background,
          appBar: AppBar(
            backgroundColor: colors.background,
            surfaceTintColor: Colors.transparent,
            title: Text(
              'Appearance',
              style: AppTypography.display(color: colors.text, fontSize: 18),
            ),
          ),
          body: ListView(
            padding: EdgeInsets.only(
              top: 8,
              bottom: MediaQuery.paddingOf(context).bottom + 24,
            ),
            children: [
              SettingsGroup(
                title: 'Minimal design',
                children: [
                  SettingsSwitchTile(
                    icon: LucideIcons.layers,
                    title: 'Use minimal design',
                    subtitle:
                        'Simplify all accounts and reduce motion. Keep your theme, accent and list styles.',
                    value: settings.minimalDesign,
                    onChanged: settings.setMinimalDesign,
                  ),
                  if (settings.minimalDesign) ...[
                    SettingsSwitchTile(
                      icon: LucideIcons.star,
                      title: 'Show scores in Browse',
                      value: settings.minimalBrowseScores,
                      onChanged: settings.setMinimalBrowseScores,
                    ),
                    SettingsSwitchTile(
                      icon: LucideIcons.bookmark,
                      title: 'Show library status in Browse',
                      value: settings.minimalBrowseStatus,
                      onChanged: settings.setMinimalBrowseStatus,
                    ),
                  ],
                ],
              ),
              SettingsGroup(
                title: 'Theme',
                children: [
                  SettingsTile(
                    icon: LucideIcons.sun_moon,
                    title: 'Theme mode',
                    subtitle: _modeName(settings.themeMode),
                    onTap: () => showSettingsPicker<AppThemeMode>(
                      context,
                      title: 'Theme mode',
                      selected: settings.themeMode,
                      options: AppThemeMode.values,
                      label: _modeName,
                      select: settings.setThemeMode,
                    ),
                  ),
                  SettingsTile(
                    icon: LucideIcons.moon,
                    title: 'Dark theme',
                    subtitle: dark.name,
                    onTap: () => showSettingsPicker<String>(
                      context,
                      title: 'Dark theme',
                      selected: settings.darkThemeId,
                      options: ThadamPresets.allDark.map((p) => p.id).toList(),
                      label: (id) => ThadamPresets.allDark
                          .firstWhere((p) => p.id == id)
                          .name,
                      preview: (id) => _palettePreview(
                        ThadamPresets.allDark
                            .firstWhere((p) => p.id == id)
                            .palette
                            .background,
                        ThadamPresets.allDark
                            .firstWhere((p) => p.id == id)
                            .palette
                            .accent,
                      ),
                      select: settings.setDarkThemeId,
                    ),
                  ),
                  SettingsTile(
                    icon: LucideIcons.sun,
                    title: 'Light theme',
                    subtitle: light.name,
                    onTap: () => showSettingsPicker<String>(
                      context,
                      title: 'Light theme',
                      selected: settings.lightThemeId,
                      options: ThadamPresets.allLight.map((p) => p.id).toList(),
                      label: (id) => ThadamPresets.allLight
                          .firstWhere((p) => p.id == id)
                          .name,
                      preview: (id) => _palettePreview(
                        ThadamPresets.allLight
                            .firstWhere((p) => p.id == id)
                            .palette
                            .background,
                        ThadamPresets.allLight
                            .firstWhere((p) => p.id == id)
                            .palette
                            .accent,
                      ),
                      select: settings.setLightThemeId,
                    ),
                  ),
                ],
              ),
              SettingsGroup(
                title: 'Color',
                children: [
                  SettingsTile(
                    icon: LucideIcons.palette,
                    title: 'Accent color',
                    subtitle: accentName.isEmpty
                        ? 'Custom color'
                        : accentName.first.key,
                    onTap: () => showSettingsPicker<int>(
                      context,
                      title: 'Accent color',
                      selected: settings.accentOverride,
                      options: _accents.values.toList(),
                      label: (value) => _accents.entries
                          .firstWhere((e) => e.value == value)
                          .key,
                      preview: (value) => _palettePreview(
                        colors.surface,
                        value == 0 ? colors.accent : Color(value),
                      ),
                      select: settings.setAccentOverride,
                    ),
                  ),
                  SettingsTile(
                    icon: LucideIcons.pipette,
                    title: 'Custom accent color',
                    subtitle: settings.accentOverride == 0
                        ? 'Choose a hex color'
                        : '#${settings.accentOverride.toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}',
                    onTap: () => _customColor(context, settings),
                  ),
                ],
              ),
              SettingsGroup(
                title: 'Typography',
                children: [
                  SettingsTile(
                    icon: LucideIcons.heading_1,
                    title: 'Heading font',
                    subtitle: settings.displayFontFamily,
                    onTap: () => showSettingsPicker<String>(
                      context,
                      title: 'Heading font',
                      selected: settings.displayFontFamily,
                      options: AppTypography.availableDisplayFonts,
                      label: (font) => font,
                      fontPreview: true,
                      select: settings.setDisplayFontFamily,
                    ),
                  ),
                  SettingsTile(
                    icon: LucideIcons.type,
                    title: 'Body font',
                    subtitle: settings.bodyFontFamily,
                    onTap: () => showSettingsPicker<String>(
                      context,
                      title: 'Body font',
                      selected: settings.bodyFontFamily,
                      options: AppTypography.availableBodyFonts,
                      label: (font) => font,
                      fontPreview: true,
                      select: settings.setBodyFontFamily,
                    ),
                  ),
                ],
              ),
              SettingsGroup(
                title: 'Preview',
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Your next favorite',
                          style: AppTypography.display(
                            color: colors.text,
                            fontSize: 20,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          SettingsManager().activeProvider ==
                                  AppServiceProvider.mangabaka
                              ? 'Track your reading with Thadam.'
                              : 'Track anime and manga with Thadam.',
                          style: AppTypography.sans(
                            color: colors.textMuted,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Icon(
                              LucideIcons.book_open,
                              size: 18,
                              color: colors.accent,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Your selected accent',
                              style: TextStyle(color: colors.accent),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  String _modeName(AppThemeMode mode) => switch (mode) {
    AppThemeMode.system => 'Use device setting',
    AppThemeMode.light => 'Light',
    AppThemeMode.dark => 'Dark',
  };

  Widget _palettePreview(Color background, Color accent) => Container(
    width: 40,
    height: 40,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: Colors.grey.withValues(alpha: .5)),
    ),
    child: Container(
      width: 18,
      height: 18,
      decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
    ),
  );

  Future<void> _customColor(
    BuildContext context,
    SettingsManager settings,
  ) async {
    final controller = TextEditingController(
      text: settings.accentOverride == 0
          ? ''
          : settings.accentOverride
                .toRadixString(16)
                .padLeft(8, '0')
                .substring(2)
                .toUpperCase(),
    );
    String? error;
    final value = await showDialog<int>(
      context: context,
      animationStyle: context.thadamAnimationStyle,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Custom accent color'),
          content: TextField(
            controller: controller,
            autofocus: true,
            maxLength: 7,
            decoration: InputDecoration(
              labelText: 'Hex color',
              hintText: '#00BCD4',
              errorText: error,
            ),
            onChanged: (_) {
              if (error != null) setState(() => error = null);
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                final hex = controller.text.trim().replaceFirst('#', '');
                if (!RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(hex)) {
                  setState(
                    () => error = 'Enter six hex digits, such as 00BCD4.',
                  );
                  return;
                }
                Navigator.pop(
                  dialogContext,
                  0xFF000000 | int.parse(hex, radix: 16),
                );
              },
              child: const Text('Apply'),
            ),
          ],
        ),
      ),
    );
    // Let the closing dialog finish using its text field before disposing it.
    await Future<void>.delayed(const Duration(milliseconds: 250));
    controller.dispose();
    if (value != null) await settings.setAccentOverride(value);
  }
}
