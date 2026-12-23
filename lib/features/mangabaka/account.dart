import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/features/settings/widgets/settings_tile.dart';
import 'package:thadam/features/settings/widgets/account_picker.dart';
import 'client.dart';

class MangaBakaAccount extends StatelessWidget {
  const MangaBakaAccount({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: mangaBaka,
    builder: (context, _) => Scaffold(
      backgroundColor: context.thadamColors.background,
      appBar: AppBar(title: const Text('Accounts')),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 12),
        children: [
          ProviderSelector(onConnect: mangaBaka.signIn),
          SettingsGroup(
            title: 'MANGABAKA ACCOUNT',
            children: [
              if (mangaBaka.connected)
                SettingsTile(
                  icon: LucideIcons.log_out,
                  title: 'Disconnect MangaBaka',
                  subtitle: 'Remove this sign-in from Thadam',
                  onTap: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      animationStyle: context.thadamAnimationStyle,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Disconnect MangaBaka?'),
                        content: const Text(
                          'Your library will stay on MangaBaka.',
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
                    if (confirm == true) await mangaBaka.disconnect();
                  },
                )
              else
                SettingsTile(
                  icon: LucideIcons.globe,
                  title: mangaBaka.waiting
                      ? 'Restart sign-in'
                      : 'Sign in to MangaBaka',
                  subtitle:
                      mangaBaka.error ??
                      (mangaBaka.waiting
                          ? 'Finish signing in with your browser'
                          : 'Connect your library, lists, stacks and profile'),
                  onTap: mangaBaka.signIn,
                ),
            ],
          ),
        ],
      ),
    ),
  );
}
