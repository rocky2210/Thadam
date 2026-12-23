import 'package:thadam/features/simkl/client.dart' show simkl;
import 'package:thadam/features/myanimelist/client.dart' show malClient;
import 'package:flutter/material.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/theme/app_typography.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:thadam/features/auth/services/auth_service.dart';
import 'package:thadam/features/mangabaka/client.dart';
import 'package:thadam/features/settings/widgets/settings_tile.dart';
import 'package:thadam/features/settings/screens/accounts_settings_screen.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:thadam/core/di/service_locator.dart';
import 'package:thadam/core/settings/settings_enums.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/core/widgets/thadam_snack_bar.dart';

typedef _Selection = ({AppServiceProvider provider, int? aniListId});

Future<void> _select(
  BuildContext context,
  _Selection selection, {
  required bool fromProfile,
}) async {
  final navigator = Navigator.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final auth = getIt<AuthService>();
  final settings = SettingsManager();
  final provider = selection.provider;
  final id = selection.aniListId;
  try {
    if (id != null && auth.currentAccountFor(provider.name)?.id != id) {
      if (!await auth.switchAccount(id)) {
        throw StateError('Account unavailable');
      }
    }
    if (!navigator.mounted) return;
    final connected = provider == AppServiceProvider.simkl
        ? simkl.connected
        : provider == AppServiceProvider.myanimelist
        ? malClient.connected
        : provider == AppServiceProvider.mangabaka
        ? mangaBaka.connected
        : auth.isLoggedInFor(provider.name);
    final changed = settings.activeProvider != provider;
    await settings.setActiveProvider(provider);
    if (!navigator.mounted) return;
    if (!connected && fromProfile) {
      navigator.push(
        MaterialPageRoute<void>(builder: (_) => const AccountsSettingsScreen()),
      );
    } else if (changed && connected && !fromProfile) {
      navigator.popUntil((route) => route.isFirst);
    }
  } catch (_) {
    if (messenger.mounted) {
      messenger.showSnackBar(
        ThadamSnackBar(
          content: const Text('Could not switch accounts. Please try again.'),
        ),
      );
    }
  }
}

Future<void> showAccountPicker(BuildContext context) async {
  final colors = context.thadamColors;
  final selection = await showModalBottomSheet<_Selection>(
    context: context,
    sheetAnimationStyle: context.thadamAnimationStyle,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: colors.background,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: colors.border,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Tracking account',
                    style: AppTypography.sans(color: colors.text, fontSize: 24),
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  icon: const Icon(LucideIcons.x),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _AccountChoices(
              allAccounts: true,
              onSelected: (choice) => Navigator.pop(ctx, choice),
            ),
          ],
        ),
      ),
    ),
  );
  if (context.mounted && selection != null) {
    await _select(context, selection, fromProfile: true);
  }
}

class ProviderSelector extends StatelessWidget {
  const ProviderSelector({super.key, required this.onConnect});
  final VoidCallback onConnect;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SettingsSectionHeader('Active provider'),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: _AccountChoices(
          allAccounts: false,
          onSelected: (selection) {
            if (selection.provider == SettingsManager().activeProvider) {
              final connected = selection.provider == AppServiceProvider.simkl
                  ? simkl.connected
                  : selection.provider == AppServiceProvider.myanimelist
                  ? malClient.connected
                  : selection.provider == AppServiceProvider.mangabaka
                  ? mangaBaka.connected
                  : selection.aniListId != null;
              if (!connected) onConnect();
              return;
            }
            _select(context, selection, fromProfile: false);
          },
        ),
      ),
    ],
  );
}

class _AccountChoices extends StatelessWidget {
  const _AccountChoices({required this.allAccounts, required this.onSelected});
  final bool allAccounts;
  final ValueChanged<_Selection> onSelected;
  @override
  Widget build(BuildContext context) {
    final auth = getIt<AuthService>();
    final settings = SettingsManager();
    const ani = AppServiceProvider.anilist;
    const mal = AppServiceProvider.myanimelist;
    const mb = AppServiceProvider.mangabaka;
    return ListenableBuilder(
      listenable: Listenable.merge([
        auth,
        settings,
        mangaBaka,
        malClient,
        simkl,
      ]),
      builder: (context, _) {
        final active = settings.activeProvider;
        final current = auth.currentAccountFor(ani.name);
        return Column(
          spacing: 10,
          children: [
            for (final account
                in allAccounts && current != null
                    ? auth.accountsFor(ani.name)
                    : [current])
              _AccountTile(
                provider: ani,
                active: active == ani && account?.id == current?.id,
                connected: account != null,
                name: account?.name,
                avatar: account?.avatarUrl,
                onTap: () =>
                    onSelected((provider: ani, aniListId: account?.id)),
              ),
            _AccountTile(
              provider: AppServiceProvider.simkl,
              active: active == AppServiceProvider.simkl,
              connected: simkl.connected,
              name: simkl.name,
              avatar: simkl.avatar,
              onTap: () => onSelected((
                provider: AppServiceProvider.simkl,
                aniListId: null,
              )),
            ),
            _MalChoice(
              key: ValueKey(('mal', malClient.generation)),
              active: active == mal,
              onTap: () => onSelected((provider: mal, aniListId: null)),
            ),
            _MangaBakaChoice(
              key: ValueKey(mangaBaka.generation),
              active: active == mb,
              onTap: () => onSelected((provider: mb, aniListId: null)),
            ),
          ],
        );
      },
    );
  }
}

class _MangaBakaChoice extends StatefulWidget {
  const _MangaBakaChoice({
    super.key,
    required this.active,
    required this.onTap,
  });
  final bool active;
  final VoidCallback onTap;
  @override
  State<_MangaBakaChoice> createState() => _MangaBakaChoiceState();
}

class _MangaBakaChoiceState extends State<_MangaBakaChoice> {
  late final profile = mangaBaka.connected && mangaBaka.identity?['id'] == null
      ? mangaBaka.user()
      : null;
  @override
  Widget build(BuildContext context) => FutureBuilder<Json>(
    future: profile,
    initialData: mangaBaka.identity,
    builder: (context, snapshot) {
      final user = snapshot.data ?? mangaBaka.identity;
      return _AccountTile(
        provider: AppServiceProvider.mangabaka,
        active: widget.active,
        connected: mangaBaka.connected,
        name: user?['preferred_username'] ?? user?['nickname'] ?? user?['name'],
        avatar: user?['picture'],
        onTap: widget.onTap,
      );
    },
  );
}

class _MalChoice extends StatefulWidget {
  const _MalChoice({super.key, required this.active, required this.onTap});
  final bool active;
  final VoidCallback onTap;
  @override
  State<_MalChoice> createState() => _MalChoiceState();
}

class _MalChoiceState extends State<_MalChoice> {
  late final profile = malClient.connected && malClient.identity?['id'] == null
      ? malClient.user()
      : null;
  @override
  Widget build(BuildContext context) => FutureBuilder<Json>(
    future: profile,
    initialData: malClient.identity,
    builder: (context, snapshot) {
      final user = snapshot.data ?? malClient.identity;
      return _AccountTile(
        provider: AppServiceProvider.myanimelist,
        active: widget.active,
        connected: malClient.connected,
        name: user?['name'],
        avatar: user?['picture'],
        onTap: widget.onTap,
      );
    },
  );
}

class _AccountTile extends StatelessWidget {
  const _AccountTile({
    required this.provider,
    required this.active,
    required this.connected,
    required this.name,
    required this.avatar,
    required this.onTap,
  });
  final AppServiceProvider provider;
  final bool active, connected;
  final String? name, avatar;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    final accent = colors.accent;
    final fallback = ColoredBox(
      color: colors.surfaceRaised,
      child: Icon(provider.icon, color: colors.textMuted),
    );
    final handle = name?.trim() ?? '';
    return Semantics(
      selected: active,
      button: true,
      child: Material(
        color: active
            ? Color.lerp(colors.surface, accent, .12)
            : colors.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: active ? accent : colors.border,
            width: active ? 1.5 : 1,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox.square(
                    dimension: 44,
                    child: avatar?.isNotEmpty == true
                        ? CachedNetworkImage(
                            imageUrl: avatar!,
                            fit: BoxFit.cover,
                            memCacheWidth: 128,
                            errorWidget: (_, _, _) => fallback,
                          )
                        : fallback,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            provider.displayName,
                            style: AppTypography.sans(
                              color: active ? accent : colors.text,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (active) const ActivePill(),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        !connected
                            ? 'Tap to connect'
                            : handle.isEmpty
                            ? 'Connected'
                            : '@$handle',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.sans(
                          color: colors.textMuted,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  !connected
                      ? LucideIcons.circle_plus
                      : active
                      ? LucideIcons.circle_check
                      : LucideIcons.arrow_left_right,
                  color: active ? accent : colors.textMuted,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
