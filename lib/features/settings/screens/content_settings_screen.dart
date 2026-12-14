import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/theme/app_typography.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/features/settings/widgets/settings_tile.dart';

class ContentSettingsScreen extends StatelessWidget {
  const ContentSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    final settings = SettingsManager();

    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: colors.background,
          appBar: AppBar(
            backgroundColor: colors.background,
            title: Text(
              'CONTENT',
              style: AppTypography.display(color: colors.text, fontSize: 18),
            ),
          ),
          body: ListView(
            padding: const EdgeInsets.symmetric(vertical: 12),
            children: [
              SettingsGroup(
                title: 'MATURE CONTENT (18+)',
                children: [
                  SettingsSwitchTile(
                    icon: LucideIcons.shield_exclamation_point,
                    title: 'Show Adult Content',
                    subtitle:
                        'Include 18+ titles in Browse search and suggestions',
                    value: settings.showAdultContent,
                    onChanged: settings.setShowAdultContent,
                  ),
                  if (settings.showAdultContent)
                    SettingsSwitchTile(
                      icon: LucideIcons.eye_off,
                      title: 'Blur Adult Covers',
                      subtitle:
                          'Apply a heavy blur over 18+ media cover images',
                      value: settings.blurAdultContent,
                      onChanged: settings.setBlurAdultContent,
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
