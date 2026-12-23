import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/features/settings/widgets/settings_tile.dart';
import 'package:thadam/features/settings/widgets/account_picker.dart';
import 'client.dart';

class SimklAccount extends StatelessWidget {
  const SimklAccount({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: simkl,
    builder: (context, _) => Scaffold(
      backgroundColor: context.thadamColors.background,
      appBar: AppBar(title: const Text('Accounts')),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 12),
        children: [
          ProviderSelector(onConnect: simkl.signIn),
          SettingsGroup(
            title: 'SIMKL ACCOUNT',
            children: [
              if (simkl.connected)
                SettingsTile(
                  icon: LucideIcons.log_out,
                  title: 'Disconnect Simkl',
                  subtitle: 'Remove this sign-in from Thadam',
                  onTap: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      animationStyle: context.thadamAnimationStyle,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Disconnect Simkl?'),
                        content: const Text('Your library will stay on Simkl.'),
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
                    if (confirm == true) await simkl.disconnect();
                  },
                )
              else
                SettingsTile(
                  icon: LucideIcons.globe,
                  title: simkl.waiting ? 'Restart sign-in' : 'Sign in to Simkl',
                  subtitle:
                      simkl.error ??
                      (simkl.waiting
                          ? 'Finish signing in with your browser'
                          : 'Sync movie lists, ratings and episode progress for TV series and anime.'),
                  onTap: simkl.signIn,
                ),
              if (!simkl.connected)
                SettingsTile(
                  icon: LucideIcons.key,
                  title: 'Sign in with legacy OAuth V1',
                  subtitle: 'Only for older Simkl app registrations',
                  onTap: () => simkl.signIn(legacy: true),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}
