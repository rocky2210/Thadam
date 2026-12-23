import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/features/settings/widgets/settings_tile.dart';
import 'package:thadam/features/settings/widgets/account_picker.dart';
import 'client.dart';

class MyAnimeListAccount extends StatelessWidget {
  const MyAnimeListAccount({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: malClient,
    builder: (context, _) => Scaffold(
      backgroundColor: context.thadamColors.background,
      appBar: AppBar(title: const Text('Accounts')),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 12),
        children: [
          ProviderSelector(onConnect: malClient.signIn),
          SettingsGroup(
            title: 'MYANIMELIST ACCOUNT',
            children: [
              if (malClient.connected)
                SettingsTile(
                  icon: LucideIcons.log_out,
                  title: 'Disconnect MyAnimeList',
                  subtitle: 'Remove this sign-in from Thadam',
                  onTap: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      animationStyle: context.thadamAnimationStyle,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Disconnect MyAnimeList?'),
                        content: const Text(
                          'Your library will stay on MyAnimeList.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: const Text('Cancel'),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text('Disconnect'),
                          ),
                        ],
                      ),
                    );
                    if (confirm == true) await malClient.disconnect();
                  },
                )
              else
                SettingsTile(
                  icon: LucideIcons.globe,
                  title: malClient.waiting
                      ? 'Restart sign-in'
                      : 'Sign in to MyAnimeList',
                  subtitle:
                      malClient.error ??
                      (malClient.waiting
                          ? 'Finish signing in with your browser'
                          : 'Track anime and manga with your MyAnimeList account'),
                  onTap: malClient.signIn,
                ),
            ],
          ),
        ],
      ),
    ),
  );
}
