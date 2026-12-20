import 'package:thadam/core/widgets/design/thadam_nav.dart';
import 'package:flutter/material.dart';
import 'package:thadam/core/widgets/design/thadam_refresh_indicator.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/theme/app_typography.dart';
import 'package:thadam/core/constants/app_constants.dart';
import 'package:thadam/core/di/service_locator.dart';
import 'package:thadam/core/settings/settings_enums.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/features/activity/activity_screen.dart';
import 'package:thadam/features/auth/services/auth_service.dart';
import 'package:thadam/features/auth/models/stored_account.dart';
import 'package:thadam/features/editorial/editorial_screen.dart';
import 'package:thadam/features/notifications/notification_feed_screen.dart';
import 'package:thadam/features/profile/services/user_service.dart';
import 'package:thadam/features/profile/screens/user_connections_screen.dart';
import 'package:thadam/features/profile/models/user_profile.dart';
import 'package:thadam/features/profile/widgets/profile_stat_card.dart';
import 'package:thadam/features/profile/widgets/profile_favorites_section.dart';
import 'package:thadam/features/profile/widgets/profile_media_summaries.dart';
import 'package:thadam/features/settings/screens/settings_hub_screen.dart';
import 'package:thadam/features/bookmarks/screens/bookmarks_screen.dart';
import 'package:thadam/features/settings/screens/accounts_settings_screen.dart';
import 'package:thadam/features/settings/widgets/settings_tile.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final AuthService _auth = getIt<AuthService>();
  final UserService _userService = getIt<UserService>();
  UserProfile? _profile;
  bool _loading = false;
  bool _bioExpanded = false;
  String? _followers;
  String? _following;
  int _requestVersion = 0;

  @override
  void initState() {
    super.initState();
    _loadUser();
  }

  Future<void> _loadUser() async {
    final requestVersion = ++_requestVersion;
    final accountId = _auth.currentAccount?.id;
    if (accountId == null) {
      setState(() {
        _profile = null;
        _loading = false;
      });
      return;
    }
    setState(() {
      _loading = true;
      _followers = null;
      _following = null;
    });
    final p = await _userService.fetchCurrentUser();
    if (mounted &&
        requestVersion == _requestVersion &&
        _auth.currentAccount?.id == accountId) {
      setState(() {
        _profile = p;
        _loading = false;
      });
      if (p != null) {
        final counts = await _userService.fetchSocialCounts(accountId);
        if (mounted &&
            requestVersion == _requestVersion &&
            _auth.currentAccount?.id == accountId) {
          setState(() {
            _followers = counts[0];
            _following = counts[1];
          });
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    final settings = SettingsManager();

    return ListenableBuilder(
      listenable: Listenable.merge([_auth, settings]),
      builder: (context, _) {
        final activeProvider = settings.activeProvider;
        final currentAccount = _auth.currentAccount;
        final isLoggedIn = currentAccount != null;
        final actionStyle = MediaQuery.sizeOf(context).width < 410
            ? IconButton.styleFrom(
                minimumSize: const Size(42, 48),
                padding: EdgeInsets.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              )
            : null;

        return Scaffold(
          backgroundColor: colors.background,
          appBar: AppBar(
            backgroundColor: colors.background,
            elevation: 0,
            toolbarHeight: 76,
            titleSpacing: 16,
            title: Text(
              'Profile',
              style: AppTypography.sans(color: colors.text, fontSize: 26),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            actions: [
              IconButton(
                style: actionStyle,
                icon: Icon(LucideIcons.refresh_cw, color: colors.textMuted),
                onPressed: _loading ? null : _loadUser,
                tooltip: 'Refresh profile',
              ),
              IconButton(
                style: actionStyle,
                icon: Icon(LucideIcons.settings, color: colors.textMuted),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SettingsHubScreen()),
                ),
                tooltip: 'Settings',
              ),
            ],
          ),
          body: ThadamRefreshIndicator(
            onRefresh: _loadUser,
            child: ListView(
              padding: EdgeInsets.only(
                top: 12,
                bottom: context.bottomBarPadding + 16,
              ),
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                if (_loading) const LinearProgressIndicator(),

                if (!isLoggedIn) ...[
                  _buildGuestBanner(colors, activeProvider),
                  const _ProfileShortcuts(),
                ] else
                  _buildUserProfile(colors, currentAccount),
                const SizedBox(height: 16),
                const SettingsSectionHeader('ACCOUNT & APP'),
                SettingsTile(
                  icon: LucideIcons.users,
                  title: 'AniList account',
                  subtitle: 'Manage your AniList connection',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const AccountsSettingsScreen(),
                    ),
                  ),
                ),
                SettingsTile(
                  icon: LucideIcons.sliders_horizontal,
                  title: 'App Preferences',
                  subtitle: 'General, appearance, list customization, content',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const SettingsHubScreen(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildGuestBanner(ThadamColors colors, AppServiceProvider provider) {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppConstants.cardRadius),
        border: Border.all(color: colors.border, width: 0.5),
      ),
      child: Column(
        children: [
          CircleAvatar(
            radius: 36,
            backgroundColor: colors.accent.withValues(alpha: 0.15),
            child: Icon(provider.icon, size: 31, color: colors.accent),
          ),
          const SizedBox(height: 16),
          Text(
            'GUEST USER',
            style: AppTypography.display(color: colors.text, fontSize: 18),
          ),
          const SizedBox(height: 6),
          Text(
            'Connect your ${provider.displayName} account in Settings to view your profile and synchronize lists.',
            textAlign: TextAlign.center,
            style: AppTypography.sans(color: colors.textMuted, fontSize: 13),
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const AccountsSettingsScreen(),
                ),
              ).then((_) => _loadUser());
            },
            child: Text('CONNECT ${provider.displayName.toUpperCase()}'),
          ),
        ],
      ),
    );
  }

  Widget _buildUserProfile(ThadamColors colors, StoredAccount account) {
    return Column(
      children: [
        if (account.bannerUrl != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: CachedNetworkImage(
                imageUrl: account.bannerUrl!,
                height: 130,
                width: double.infinity,
                fit: BoxFit.cover,
                errorWidget: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
          ),
        // User card
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(AppConstants.cardRadius),
            border: Border.all(color: colors.border, width: 0.5),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(32),
                child:
                    (account.avatarUrl != null && account.avatarUrl!.isNotEmpty)
                    ? CachedNetworkImage(
                        imageUrl: account.avatarUrl!,
                        width: 64,
                        height: 64,
                        fit: BoxFit.cover,
                        errorWidget: (_, __, ___) =>
                            _avatarPlaceholder(colors, account.name),
                      )
                    : _avatarPlaceholder(colors, account.name),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      account.name,
                      style: AppTypography.display(
                        color: colors.text,
                        fontSize: 20,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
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
                            account.providerDisplayName.toUpperCase(),
                            style: AppTypography.display(
                              color: colors.accent,
                              fontSize: 10,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Connected',
                          style: AppTypography.sans(
                            color: colors.textMuted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (_profile == null && !_loading)
          TextButton.icon(
            onPressed: _loadUser,
            icon: const Icon(LucideIcons.refresh_cw),
            label: const Text('Retry statistics'),
          ),
        if (_profile?.about?.isNotEmpty == true)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _profile!.about!,
                  maxLines: _bioExpanded ? null : 2,
                  overflow: _bioExpanded
                      ? TextOverflow.visible
                      : TextOverflow.ellipsis,
                  style: AppTypography.sans(
                    color: colors.textMuted,
                    fontSize: 13,
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _bioExpanded = !_bioExpanded),
                  child: Text(_bioExpanded ? 'Close' : 'Show more'),
                ),
              ],
            ),
          ),
        const _ProfileShortcuts(),
        const SizedBox(height: 16),
        if (_profile case final profile? when profile.id == account.id)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: Column(
              children: [
                ProfileMediaSummaries(profile: profile),
                const SizedBox(height: 20),
                ProfileFavoritesSection(
                  key: ValueKey(account.id),
                  profile: profile,
                ),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: ProfileStatCard(
                  label: 'FOLLOWERS',
                  value: _followers ?? '—',
                  icon: LucideIcons.users,
                  onTap: () =>
                      _openConnections(account.id, UserConnections.followers),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ProfileStatCard(
                  label: 'FOLLOWING',
                  value: _following ?? '—',
                  icon: LucideIcons.user_plus,
                  onTap: () =>
                      _openConnections(account.id, UserConnections.following),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _avatarPlaceholder(ThadamColors colors, String name) {
    return Container(
      width: 64,
      height: 64,
      color: colors.accent.withValues(alpha: 0.2),
      alignment: Alignment.center,
      child: Text(
        name.isNotEmpty ? name[0].toUpperCase() : 'U',
        style: AppTypography.display(color: colors.accent, fontSize: 24),
      ),
    );
  }

  void _openConnections(int userId, UserConnections tab) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => UserConnectionsScreen(userId: userId, initialTab: tab),
      ),
    );
  }
}

class _ProfileShortcuts extends StatelessWidget {
  const _ProfileShortcuts();

  static const _rows = [
    [
      (
        LucideIcons.bookmark,
        'Bookmarks',
        'Saved anime & manga',
        BookmarksScreen(),
      ),
      (
        LucideIcons.activity,
        'Activity',
        'Your recent updates',
        ActivityScreen(),
      ),
    ],
    [
      (
        LucideIcons.bell,
        'Notifications',
        'Alerts & updates',
        NotificationFeedScreen(),
      ),
      (LucideIcons.newspaper, 'News', 'Anime & manga news', EditorialScreen()),
    ],
  ];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        spacing: 8,
        children: [
          for (final row in _rows)
            IntrinsicHeight(
              child: Row(
                spacing: 8,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (icon, title, subtitle, destination) in row)
                    Expanded(
                      child: _ProfileShortcut(
                        icon: icon,
                        title: title,
                        subtitle: subtitle,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(builder: (_) => destination),
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _ProfileShortcut extends StatelessWidget {
  const _ProfileShortcut({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppConstants.cardRadius),
      side: BorderSide(color: colors.border, width: 0.5),
    );

    return Material(
      color: colors.surface,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          child: Row(
            children: [
              Icon(icon, color: colors.textMuted, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTypography.sans(
                        color: colors.text,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: AppTypography.sans(
                        color: colors.textMuted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                LucideIcons.chevron_right,
                color: colors.textMuted,
                size: 14,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
