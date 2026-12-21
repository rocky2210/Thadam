import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/core/settings/settings_enums.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/features/settings/widgets/settings_tile.dart';
import 'package:thadam/features/settings/screens/accounts_settings_screen.dart';
import 'client.dart';

class ProviderSelector extends StatelessWidget {
  const ProviderSelector({super.key});
  @override
  Widget build(BuildContext context) {
    final settings = SettingsManager();
    return SettingsGroup(
      title: 'ACTIVE PROVIDER',
      children: [
        for (final provider in AppServiceProvider.values)
          SettingsTile(
            icon: provider.icon,
            title: provider.displayName,
            subtitle: settings.activeProvider == provider
                ? 'Active'
                : 'Switch to ${provider.displayName}',
            onTap: () {
              if (settings.activeProvider == provider) return;
              final navigator = Navigator.of(context);
              settings.setActiveProvider(provider);
              navigator.popUntil((route) => route.isFirst);
              if (provider == AppServiceProvider.mangabaka &&
                  !mangaBaka.connected) {
                navigator.push(
                  MaterialPageRoute(
                    builder: (_) => const AccountsSettingsScreen(),
                  ),
                );
              }
            },
          ),
      ],
    );
  }
}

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
          const ProviderSelector(),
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
