import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:thadam/core/settings/settings_enums.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/core/settings/sound_player.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/features/settings/widgets/settings_tile.dart';

class NotificationSettingsScreen extends StatelessWidget {
  const NotificationSettingsScreen({super.key});

  Future<void> _choose(
    BuildContext context, {
    required bool notification,
  }) async {
    final settings = SettingsManager();
    final current = notification
        ? settings.notificationSound
        : settings.listSound;
    final colors = context.thadamColors;
    final selected = await showModalBottomSheet<AppSound>(
      context: context,
      sheetAnimationStyle: context.thadamAnimationStyle,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: colors.surface,
      builder: (sheet) => SafeArea(
        top: false,
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 12),
          children: [
            SettingsSectionHeader(
              notification ? 'NOTIFICATION SOUND' : 'MY LIST SOUND',
            ),
            for (final sound in AppSound.values)
              ListTile(
                leading: Icon(
                  current == sound
                      ? LucideIcons.circle_check
                      : LucideIcons.circle,
                  color: current == sound ? colors.accent : colors.textMuted,
                ),
                title: Text(sound.label),
                selected: current == sound,
                selectedColor: colors.accent,
                onTap: () => Navigator.pop(sheet, sound),
                trailing: sound == AppSound.off
                    ? null
                    : IconButton(
                        tooltip: 'Preview ${sound.label}',
                        icon: const Icon(LucideIcons.play),
                        onPressed: () =>
                            SoundPlayer.play(sound, notification: notification),
                      ),
              ),
          ],
        ),
      ),
    );
    SoundPlayer.play(AppSound.off);
    if (selected == null) return;
    if (notification) {
      await settings.setNotificationSound(selected);
    } else {
      await settings.setListSound(selected);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = SettingsManager();
    final colors = context.thadamColors;
    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(title: const Text('Notifications')),
      body: ListenableBuilder(
        listenable: settings,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.symmetric(vertical: 12),
          children: [
            SettingsGroup(
              title: 'SOUNDS',
              children: [
                SettingsTile(
                  icon: LucideIcons.bell,
                  title: 'Notification sound',
                  subtitle: settings.notificationSound.label,
                  onTap: () => _choose(context, notification: true),
                ),
                SettingsTile(
                  icon: LucideIcons.list,
                  title: 'My List sound',
                  subtitle: settings.listSound.label,
                  onTap: () => _choose(context, notification: false),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Text(
                'These settings apply to all services. My List plays a sound when a +1 update succeeds. Turning off notification sounds keeps alerts visible.',
                style: TextStyle(color: colors.textMuted, height: 1.5),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
