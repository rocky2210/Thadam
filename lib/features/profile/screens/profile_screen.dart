import 'package:thadam/features/profile/widgets/profile_layout.dart';
import 'package:thadam/features/profile/widgets/profile_shortcut.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/di/service_locator.dart';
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
import 'package:thadam/features/profile/widgets/profile_statistics.dart';
import 'package:thadam/features/profile/widgets/anilist_statistics.dart';
import 'package:thadam/features/profile/widgets/profile_favorites_section.dart';
import 'package:thadam/features/profile/widgets/profile_media_summaries.dart';
import 'package:thadam/features/bookmarks/screens/bookmarks_screen.dart';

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
        return ProfileLayout(
          provider: activeProvider,
          connected: isLoggedIn,
          loading: _loading,
          onRefresh: _loadUser,
          children: [
            if (isLoggedIn)
              _buildUserProfile(colors, currentAccount)
            else
              const _ProfileShortcuts(),
          ],
        );
      },
    );
  }

  Widget _buildUserProfile(ThadamColors colors, StoredAccount account) {
    return Column(
      children: [
        ProfileIdentity(
          provider: account.providerDisplayName,
          name: account.name,
          avatarUrl: account.avatarUrl,
          banner: account.bannerUrl == null
              ? null
              : CachedNetworkImage(
                  imageUrl: account.bannerUrl!,
                  fadeInDuration: colors.minimal
                      ? Duration.zero
                      : const Duration(milliseconds: 500),
                  fadeOutDuration: colors.minimal
                      ? Duration.zero
                      : const Duration(milliseconds: 1000),
                  height: 130,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorWidget: (_, _, _) => const SizedBox.shrink(),
                ),
        ),
        SizedBox(height: colors.minimal ? 8 : 16),
        if (_profile == null && !_loading)
          TextButton.icon(
            onPressed: _loadUser,
            icon: const Icon(LucideIcons.refresh_cw),
            label: const Text('Retry statistics'),
          ),
        if (_profile?.about?.isNotEmpty == true) ProfileBio(_profile!.about!),
        const _ProfileShortcuts(),
        SizedBox(height: colors.minimal ? 8 : 16),
        if (_profile case final profile? when profile.id == account.id)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: Column(
              children: [
                ProfileMediaSummaries(profile: profile),
                const SizedBox(height: 20),
                ProfileStatisticsLink(
                  label: 'Anime & Manga',
                  pages: () => {
                    for (final anime in [true, false])
                      (anime ? 'Anime' : 'Manga'): AniListStatistics(
                        key: PageStorageKey(anime),
                        profile: profile,
                        anime: anime,
                      ),
                  },
                ),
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

  @override
  Widget build(BuildContext context) => const ProfileShortcutGrid(
    shortcuts: [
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
      (
        LucideIcons.bell,
        'Notifications',
        'Alerts & updates',
        NotificationFeedScreen(),
      ),
      (LucideIcons.newspaper, 'News', 'Anime & manga news', EditorialScreen()),
    ],
  );
}
