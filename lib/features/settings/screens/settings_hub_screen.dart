import 'package:thadam/core/constants/app_constants.dart';
import 'package:thadam/features/settings/screens/about_screen.dart';
import 'package:flutter/material.dart';
import 'package:thadam/core/settings/settings_enums.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/features/settings/widgets/settings_tile.dart';
import 'package:thadam/features/settings/screens/general_settings_screen.dart';
import 'package:thadam/features/settings/screens/navigation_settings_screen.dart';
import 'package:thadam/features/settings/screens/notification_settings_screen.dart';
import 'package:thadam/features/settings/screens/appearance_settings_screen.dart';
import 'package:thadam/features/settings/screens/list_customization_screen.dart';
import 'package:thadam/features/settings/screens/content_settings_screen.dart';
import 'package:thadam/features/settings/screens/accounts_settings_screen.dart';
import 'package:thadam/features/bookmarks/screens/bookmark_backup_screen.dart';

class SettingsHubScreen extends StatelessWidget {
  const SettingsHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: colors.background,
        elevation: 0,
        title: const Text('Settings'),
      ),
      body: ListView(
        padding: const EdgeInsets.only(top: 8, bottom: 24),
        children: [
          SettingsGroup(
            title: 'APP PREFERENCES',
            children: [
              SettingsTile(
                icon: LucideIcons.compass,
                title: 'Navigation',
                subtitle: 'Floating / fixed bottom bar, start page, landscape',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const NavigationSettingsScreen(),
                  ),
                ),
              ),
              SettingsTile(
                icon: LucideIcons.settings,
                title: 'General',
                subtitle:
                    SettingsManager().activeProvider ==
                        AppServiceProvider.mangabaka
                    ? 'Title language and tooltips'
                    : SettingsManager().activeProvider ==
                          AppServiceProvider.simkl
                    ? 'Start view, title language and tooltips'
                    : 'Default language, tooltips, search behavior',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const GeneralSettingsScreen(),
                  ),
                ),
              ),
              SettingsTile(
                icon: LucideIcons.bell,
                title: 'Notifications',
                subtitle: 'Notification and My List sounds',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const NotificationSettingsScreen(),
                  ),
                ),
              ),
              SettingsTile(
                icon: LucideIcons.palette,
                title: 'Appearance',
                subtitle: 'Theme presets, dark mode, accent colour',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const AppearanceSettingsScreen(),
                  ),
                ),
              ),
              SettingsTile(
                icon: LucideIcons.layout_grid,
                title: 'List Customization',
                subtitle:
                    SettingsManager().activeProvider ==
                        AppServiceProvider.mangabaka
                    ? 'Grid styles, reading progress and scoring'
                    : SettingsManager().activeProvider ==
                          AppServiceProvider.simkl
                    ? 'Start view, status tabs, grid and list styles'
                    : 'Grid styles, progress bars, scoring, airing tags',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const ListCustomizationScreen(),
                  ),
                ),
              ),
              SettingsTile(
                icon: LucideIcons.shield_exclamation_point,
                title: 'Content',
                subtitle: 'Mature content (18+), blur adult covers',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const ContentSettingsScreen(),
                  ),
                ),
              ),
            ],
          ),
          SettingsGroup(
            title: 'ACCOUNT & SYNC',
            children: [
              SettingsTile(
                icon: LucideIcons.user,
                title: 'Accounts',
                subtitle: 'AniList, MyAnimeList, MangaBaka and Simkl',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const AccountsSettingsScreen(),
                  ),
                ),
              ),
            ],
          ),
          if (SettingsManager().activeProvider == AppServiceProvider.anilist)
            SettingsGroup(
              title: 'LOCAL DATA',
              children: [
                SettingsTile(
                  icon: LucideIcons.bookmark,
                  title: 'Bookmark backup',
                  subtitle: 'Import or export saved anime and manga',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const BookmarkBackupScreen(),
                    ),
                  ),
                ),
              ],
            ),
          SettingsGroup(
            title: 'ABOUT THADAM',
            children: [
              SettingsTile(
                icon: LucideIcons.info,
                title: 'About Thadam',
                subtitle:
                    'Version ${AppConstants.appVersion} • ${SettingsManager().activeProvider.displayName}',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const AboutScreen()),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
