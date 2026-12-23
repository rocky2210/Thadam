import 'package:thadam/features/settings/screens/my_services_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/core/settings/settings_enums.dart';
import 'package:thadam/features/settings/widgets/settings_picker.dart';
import 'package:thadam/features/settings/widgets/settings_tile.dart';

class GeneralSettingsScreen extends StatelessWidget {
  const GeneralSettingsScreen({super.key});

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
            title: const Text('GENERAL'),
          ),
          body: ListView(
            padding: const EdgeInsets.symmetric(vertical: 12),
            children: [
              if (settings.activeProvider == AppServiceProvider.simkl)
                SettingsGroup(
                  title: 'SIMKL',
                  children: [
                    SettingsTile(
                      icon: LucideIcons.tv,
                      title: 'Start view',
                      subtitle:
                          SettingsManager.simklViews[settings.simklStart]!,
                      onTap: () => showSettingsPicker<String>(
                        context,
                        title: 'Start view',
                        selected: settings.simklStart,
                        options: SettingsManager.simklViews.keys.toList(),
                        label: (v) => SettingsManager.simklViews[v]!,
                        select: settings.setSimklStart,
                      ),
                    ),
                  ],
                ),
              SettingsGroup(
                title: 'LANGUAGE',
                children: [
                  SettingsTile(
                    icon: LucideIcons.globe,
                    title: 'Title Language',
                    subtitle: _languageLabel(settings.defaultTitleLanguage),
                    onTap: () => _pickTitleLanguage(context, settings),
                  ),
                ],
              ),
              if (settings.activeProvider != AppServiceProvider.mangabaka &&
                  settings.activeProvider != AppServiceProvider.simkl)
                SettingsGroup(
                  title: 'STREAMING',
                  children: [
                    SettingsTile(
                      icon: LucideIcons.play,
                      title: 'My Services',
                      subtitle: '${settings.streamingServices.length} selected',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const MyServicesScreen(),
                        ),
                      ),
                    ),
                  ],
                ),
              SettingsGroup(
                title: 'BEHAVIOUR',
                children: [
                  SettingsSwitchTile(
                    icon: LucideIcons.info,
                    title: 'Show Tooltips',
                    subtitle: 'Display explanatory tooltips across the app',
                    value: settings.showTooltips,
                    onChanged: settings.setShowTooltips,
                  ),
                  if (settings.activeProvider == AppServiceProvider.anilist)
                    SettingsSwitchTile(
                      icon: LucideIcons.search,
                      title: 'Auto-Focus Browse Search',
                      subtitle:
                          'Immediately open the keyboard when entering Browse',
                      value: settings.autoFocusBrowseSearch,
                      onChanged: settings.setAutoFocusBrowseSearch,
                    ),
                  if (settings.activeProvider == AppServiceProvider.anilist)
                    SettingsSwitchTile(
                      icon: LucideIcons.lightbulb,
                      title: 'Search Auto-Suggestions',
                      subtitle: 'Show live suggestions while typing in search',
                      value: settings.autoSuggestSearch,
                      onChanged: settings.setAutoSuggestSearch,
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _pickTitleLanguage(
    BuildContext context,
    SettingsManager settings,
  ) => showSettingsPicker<TitleLanguage>(
    context,
    title: 'Title Language',
    selected: settings.defaultTitleLanguage,
    options: TitleLanguage.values,
    label: _languageLabel,
    select: settings.setDefaultTitleLanguage,
  );

  String _languageLabel(TitleLanguage language) => switch (language) {
    TitleLanguage.romaji => 'Romaji',
    TitleLanguage.english => 'English',
    TitleLanguage.native => 'Native',
  };
}
