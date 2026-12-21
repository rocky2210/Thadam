import 'package:thadam/core/widgets/thadam_snack_bar.dart';
import 'package:thadam/core/widgets/design/thadam_spinner.dart';
import 'package:flutter/material.dart';
import 'package:thadam/features/mangabaka/account.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/theme/app_typography.dart';
import 'package:thadam/core/di/service_locator.dart';
import 'package:thadam/core/constants/app_constants.dart';
import 'package:thadam/core/settings/settings_enums.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/features/auth/services/auth_service.dart';
import 'package:thadam/features/auth/models/stored_account.dart';
import 'package:thadam/features/settings/widgets/settings_tile.dart';

class AccountsSettingsScreen extends StatefulWidget {
  const AccountsSettingsScreen({super.key});

  @override
  State<AccountsSettingsScreen> createState() => _AccountsSettingsScreenState();
}

class _AccountsSettingsScreenState extends State<AccountsSettingsScreen> {
  final AuthService _auth = getIt<AuthService>();
  final SettingsManager _settings = SettingsManager();

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;

    return ListenableBuilder(
      listenable: Listenable.merge([_auth, _settings]),
      builder: (context, _) {
        final activeProvider = _settings.activeProvider;
        if (activeProvider == AppServiceProvider.mangabaka) {
          return const MangaBakaAccount();
        }
        final isAuthenticating = _auth.isAuthenticating;
        final currentAccount = _auth.currentAccount;
        final providerAccounts = _auth.accountsFor(activeProvider.name);

        return Scaffold(
          backgroundColor: colors.background,
          appBar: AppBar(
            backgroundColor: colors.background,
            surfaceTintColor: Colors.transparent,
            title: Text(
              'Accounts',
              style: AppTypography.display(color: colors.text, fontSize: 18),
            ),
          ),
          body: ListView(
            padding: const EdgeInsets.symmetric(vertical: 12),
            children: [
              const ProviderSelector(),
              // Authenticating banner
              if (isAuthenticating)
                Container(
                  margin: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colors.accent.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(
                      AppConstants.denseRadius,
                    ),
                    border: Border.all(color: colors.accent, width: 1),
                  ),
                  child: Row(
                    children: [
                      const ThadamSpinner(size: 18, strokeWidth: 2),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Waiting for ${_auth.currentAuthService?.toUpperCase() ?? 'service'} authorization…',
                          style: AppTypography.sans(
                            color: colors.text,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: _auth.cancelLogin,
                        child: Text(
                          'CANCEL',
                          style: TextStyle(color: colors.accent),
                        ),
                      ),
                    ],
                  ),
                ),

              // ─── Current Provider Details ──────────────────────────────
              SettingsGroup(
                title: '${activeProvider.displayName} accounts',
                children: [
                  if (providerAccounts.isNotEmpty) ...[
                    for (final account in providerAccounts)
                      _buildAccountCard(
                        account,
                        currentAccount?.id == account.id &&
                            currentAccount?.provider == activeProvider.name,
                      ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: OutlinedButton.icon(
                        icon: const Icon(LucideIcons.user_plus, size: 16),
                        label: Text(
                          'ADD ANOTHER ${activeProvider.displayName.toUpperCase()} ACCOUNT',
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: colors.accent,
                          side: BorderSide(
                            color: colors.accent.withValues(alpha: 0.5),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              AppConstants.pillRadius,
                            ),
                          ),
                        ),
                        onPressed: isAuthenticating
                            ? null
                            : () => _showConnectOptions(activeProvider),
                      ),
                    ),
                  ] else ...[
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          CircleAvatar(
                            radius: 28,
                            backgroundColor: colors.surfaceRaised,
                            child: Icon(
                              activeProvider.icon,
                              size: 26,
                              color: colors.textMuted,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'NO ${activeProvider.displayName.toUpperCase()} ACCOUNT CONNECTED',
                            style: AppTypography.display(
                              color: colors.text,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Connect your ${activeProvider.displayName} account to sync media lists and update progress effortlessly.',
                            textAlign: TextAlign.center,
                            style: AppTypography.sans(
                              color: colors.textMuted,
                              fontSize: 12,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Expanded(
                                child: ElevatedButton.icon(
                                  icon: const Icon(LucideIcons.globe, size: 16),
                                  label: const Text('BROWSER SIGN-IN'),
                                  onPressed: isAuthenticating
                                      ? null
                                      : () => _connectBrowser(activeProvider),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton.icon(
                                  icon: const Icon(LucideIcons.key, size: 16),
                                  label: const Text('API / TOKEN'),
                                  onPressed: isAuthenticating
                                      ? null
                                      : () => _showTokenDialog(activeProvider),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),

              SettingsGroup(
                title: 'Connected AniList accounts',
                children: [
                  if (_auth.accounts.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 8,
                      ),
                      child: Text(
                        'No AniList accounts connected.',
                        style: AppTypography.sans(
                          color: colors.textMuted,
                          fontSize: 13,
                        ),
                      ),
                    )
                  else
                    ..._auth.accounts.map((acc) {
                      final isCurrent =
                          currentAccount?.id == acc.id &&
                          currentAccount?.provider == acc.provider;
                      return _buildAccountCard(acc, isCurrent);
                    }),
                ],
              ),
              const SizedBox(height: 24),
            ],
          ),
        );
      },
    );
  }

  Widget _buildAccountCard(StoredAccount account, bool isActive) {
    final colors = context.thadamColors;

    return Container(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: account.avatarUrl != null && account.avatarUrl!.isNotEmpty
                ? CachedNetworkImage(
                    imageUrl: account.avatarUrl!,
                    width: 44,
                    height: 44,
                    fit: BoxFit.cover,
                    errorWidget: (_, __, ___) =>
                        _avatarPlaceholder(colors, account.name),
                  )
                : _avatarPlaceholder(colors, account.name),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        account.name,
                        style: AppTypography.sans(
                          color: colors.text,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surfaceRaised,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: colors.border.withValues(alpha: 0.5),
                        ),
                      ),
                      child: Text(
                        account.providerDisplayName.toUpperCase(),
                        style: AppTypography.display(
                          color: colors.textMuted,
                          fontSize: 9,
                        ),
                      ),
                    ),
                    if (isActive) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: colors.accent.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'ACTIVE',
                          style: AppTypography.display(
                            color: colors.accent,
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  'Connected to ${account.providerDisplayName}',
                  style: AppTypography.sans(
                    color: colors.textMuted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          if (!isActive)
            TextButton(
              onPressed: () {
                final matchProvider = AppServiceProvider.values.firstWhere(
                  (p) => p.name == account.provider,
                  orElse: () => AppServiceProvider.anilist,
                );
                _settings.setActiveProvider(matchProvider);
                _auth.switchAccount(account.id);
              },
              child: Text(
                'ACTIVATE',
                style: TextStyle(
                  color: colors.accent,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          IconButton(
            icon: Icon(LucideIcons.ellipsis_vertical, color: colors.textMuted),
            onPressed: () => _showAccountMenu(account, isActive),
          ),
        ],
      ),
    );
  }

  Widget _avatarPlaceholder(ThadamColors colors, String name) {
    return Container(
      width: 44,
      height: 44,
      color: colors.accent.withValues(alpha: 0.2),
      alignment: Alignment.center,
      child: Text(
        name.isNotEmpty ? name[0].toUpperCase() : 'U',
        style: AppTypography.display(color: colors.accent, fontSize: 18),
      ),
    );
  }

  void _showAccountMenu(StoredAccount account, bool isActive) {
    final colors = context.thadamColors;
    showModalBottomSheet(
      context: context,
      backgroundColor: colors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  '${account.name} (${account.providerDisplayName})',
                  style: AppTypography.display(
                    color: colors.text,
                    fontSize: 16,
                  ),
                ),
              ),
              if (!isActive)
                ListTile(
                  leading: Icon(LucideIcons.circle_check, color: colors.accent),
                  title: const Text('Set as Active Account & Provider'),
                  onTap: () {
                    Navigator.pop(ctx);
                    final matchProvider = AppServiceProvider.values.firstWhere(
                      (p) => p.name == account.provider,
                      orElse: () => AppServiceProvider.anilist,
                    );
                    _settings.setActiveProvider(matchProvider);
                    _auth.switchAccount(account.id);
                  },
                ),
              ListTile(
                leading: Icon(LucideIcons.log_out, color: colors.error),
                title: Text(
                  'Remove Account',
                  style: TextStyle(color: colors.error),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _confirmRemoveAccount(account);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _confirmRemoveAccount(StoredAccount account) {
    final colors = context.thadamColors;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.surface,
        title: const Text('Remove Account?'),
        content: Text(
          'Remove ${account.name} from ${account.providerDisplayName}? You will need to reconnect to track with this account.',
          style: TextStyle(color: colors.textMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('CANCEL'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _auth.removeAccount(account.id);
            },
            child: Text('REMOVE', style: TextStyle(color: colors.error)),
          ),
        ],
      ),
    );
  }

  void _showConnectOptions(AppServiceProvider provider) {
    showModalBottomSheet(
      context: context,
      backgroundColor: context.thadamColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'CONNECT ${provider.displayName.toUpperCase()}',
                style: AppTypography.display(
                  color: context.thadamColors.text,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: Icon(
                  LucideIcons.globe,
                  color: context.thadamColors.accent,
                ),
                title: const Text('Browser Sign-in (OAuth)'),
                subtitle: const Text(
                  'Quick and automatic authentication in browser',
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _connectBrowser(provider);
                },
              ),
              ListTile(
                leading: Icon(
                  LucideIcons.key,
                  color: context.thadamColors.accent,
                ),
                title: const Text('Direct Token / API Key'),
                subtitle: const Text(
                  'Paste your user token or personal API key',
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _showTokenDialog(provider);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _connectBrowser(AppServiceProvider provider) async {
    AuthResult result;
    {
      result = await _auth.login();
    }

    if (!mounted) return;
    if (result is AuthFailure) {
      ScaffoldMessenger.of(context).showSnackBar(
        ThadamSnackBar(
          content: Text('Login failed: ${result.message}'),
          backgroundColor: context.thadamColors.error,
        ),
      );
    } else if (result is AuthSuccess) {
      _settings.setActiveProvider(provider);
      ScaffoldMessenger.of(context).showSnackBar(
        ThadamSnackBar(
          content: Text(
            'Connected ${result.account.name} on ${result.account.providerDisplayName}!',
          ),
          backgroundColor: context.thadamColors.success,
        ),
      );
    }
  }

  void _showTokenDialog(AppServiceProvider provider) {
    final colors = context.thadamColors;
    final controller = TextEditingController();

    const label = 'AniList Token';
    const hint = 'Paste personal access token';

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.surface,
        title: Text(
          'Connect $label',
          style: AppTypography.display(color: colors.text, fontSize: 16),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Enter your credential to connect ${provider.displayName}:',
              style: AppTypography.sans(color: colors.textMuted, fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              decoration: InputDecoration(
                hintText: hint,
                border: const OutlineInputBorder(),
                isDense: true,
              ),
              obscureText: true,
              enableSuggestions: false,
              autocorrect: false,
              autofocus: true,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('CANCEL'),
          ),
          ElevatedButton(
            onPressed: () async {
              final text = controller.text.trim();
              if (text.isEmpty) return;
              Navigator.pop(ctx);

              AuthResult result;
              {
                result = await _auth.loginWithToken(text);
              }

              if (!mounted) return;
              if (result is AuthFailure) {
                ScaffoldMessenger.of(context).showSnackBar(
                  ThadamSnackBar(
                    content: Text('Connection failed: ${result.message}'),
                    backgroundColor: context.thadamColors.error,
                  ),
                );
              } else if (result is AuthSuccess) {
                _settings.setActiveProvider(provider);
                ScaffoldMessenger.of(context).showSnackBar(
                  ThadamSnackBar(
                    content: Text('Connected ${result.account.name}!'),
                    backgroundColor: context.thadamColors.success,
                  ),
                );
              }
            },
            child: const Text('CONNECT'),
          ),
        ],
      ),
    );
  }
}
