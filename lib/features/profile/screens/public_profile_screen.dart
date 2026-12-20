import 'package:thadam/core/di/service_locator.dart';
import 'package:thadam/core/network/anilist_client.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/widgets/thadam_snack_bar.dart';
import 'package:thadam/core/widgets/design/thadam_icon_toggle.dart';
import 'package:thadam/core/widgets/design/thadam_spinner.dart';
import 'package:thadam/core/widgets/design/thadam_media_image.dart';
import 'package:thadam/features/activity/activity_card.dart';
import 'package:thadam/features/activity/activity_screen.dart';
import 'package:thadam/features/activity/activity_service.dart';
import 'package:thadam/features/auth/services/auth_service.dart';
import 'package:thadam/features/browse/widgets/browse_media_card.dart';
import 'package:thadam/features/detail/screens/media_detail_screen.dart';
import 'package:thadam/features/detail/widgets/list_entry_editor.dart';
import 'package:thadam/features/list/widgets/thadam_list_tab_bar.dart';
import 'package:thadam/features/profile/models/user_profile.dart';
import 'package:thadam/features/profile/screens/user_connections_screen.dart';
import 'package:thadam/features/profile/services/user_service.dart';
import 'package:thadam/features/profile/widgets/profile_favorites_section.dart';
import 'package:thadam/features/profile/widgets/profile_media_summaries.dart';
import 'package:thadam/features/profile/widgets/user_page_list.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

class PublicProfileScreen extends StatelessWidget {
  const PublicProfileScreen({
    super.key,
    required this.userId,
    this.name,
    this.avatar,
  });

  final int userId;
  final String? name;
  final String? avatar;

  static Future<void> open(
    BuildContext context,
    int id, {
    String? name,
    String? avatar,
  }) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) =>
          PublicProfileScreen(userId: id, name: name, avatar: avatar),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final client = getIt<AnilistClient>();
    return ListenableBuilder(
      listenable: getIt<AuthService>(),
      builder: (_, _) => _PublicProfile(
        key: ValueKey('$userId:${client.viewerId}'),
        userId: userId,
        name: name,
        avatar: avatar,
        client: client,
      ),
    );
  }
}

class _PublicProfile extends StatefulWidget {
  const _PublicProfile({
    super.key,
    required this.userId,
    required this.name,
    required this.avatar,
    required this.client,
  });

  final int userId;
  final String? name;
  final String? avatar;
  final AnilistClient client;

  @override
  State<_PublicProfile> createState() => _PublicProfileState();
}

class _PublicProfileState extends State<_PublicProfile> {
  final _users = getIt<UserService>();
  late final int? _viewerId;
  late final _activity = ActivityInteractions(
    ActivityService(widget.client),
    _viewerId,
  );
  UserProfile? _profile;
  UserRelationship? _relationship;
  bool _failed = false;
  bool _changingFollow = false;
  bool _bioExpanded = false;

  bool get _sameAccount => mounted && widget.client.viewerId == _viewerId;

  @override
  void initState() {
    super.initState();
    _viewerId = widget.client.viewerId;
    _load();
  }

  @override
  void dispose() {
    _activity.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final result = await _users.fetchProfile(widget.userId);
      if (!_sameAccount) return;
      setState(() {
        _profile = result.profile;
        _relationship = result.relationship;
      });
    } catch (_) {
      if (_sameAccount) setState(() => _failed = true);
    }
  }

  Future<void> _toggleFollow() async {
    if (_changingFollow ||
        !_sameAccount ||
        _viewerId == null ||
        _viewerId == widget.userId) {
      return;
    }
    setState(() => _changingFollow = true);
    try {
      final relationship = await _users.toggleFollow(widget.userId);
      if (_sameAccount) setState(() => _relationship = relationship);
    } catch (_) {
      if (mounted && _sameAccount) {
        ScaffoldMessenger.of(context).showSnackBar(
          ThadamSnackBar(
            content: const Text('Could not change the follow status.'),
          ),
        );
      }
    } finally {
      if (_sameAccount) setState(() => _changingFollow = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    final profile = _profile;
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(title: Text(profile?.name ?? widget.name ?? 'Profile')),
        body: SafeArea(
          top: false,
          child: profile == null
              ? Center(
                  child: _failed
                      ? TextButton(
                          onPressed: _load,
                          child: const Text(
                            'Could not load this profile. Retry',
                          ),
                        )
                      : const ThadamSpinner(),
                )
              : NestedScrollView(
                  headerSliverBuilder: (context, _) => [
                    SliverToBoxAdapter(
                      child: Column(
                        children: [
                          if (profile.bannerUrl case final banner?
                              when banner.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: CachedNetworkImage(
                                  imageUrl: banner,
                                  width: double.infinity,
                                  height:
                                      (MediaQuery.sizeOf(context).height * .18)
                                          .clamp(48.0, 128.0)
                                          .toDouble(),
                                  fit: BoxFit.cover,
                                  errorWidget: (_, _, _) =>
                                      const SizedBox.shrink(),
                                ),
                              ),
                            ),
                          _header(context, profile),
                        ],
                      ),
                    ),
                    SliverOverlapAbsorber(
                      handle: NestedScrollView.sliverOverlapAbsorberHandleFor(
                        context,
                      ),
                      sliver: PinnedHeaderSliver(
                        child: Material(
                          color: colors.background,
                          child: TabBar(
                            labelColor: colors.accent,
                            indicatorColor: colors.accent,
                            tabs: const [
                              Tab(text: 'Overview'),
                              Tab(text: 'Activity'),
                              Tab(text: 'Anime'),
                              Tab(text: 'Manga'),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                  body: Builder(
                    builder: (context) {
                      final tabs = DefaultTabController.of(context);
                      return ListenableBuilder(
                        listenable: tabs,
                        builder: (context, _) => TabBarView(
                          controller: tabs,
                          children: [
                            _overview(
                              context,
                              profile,
                              active: tabs.index == 0,
                            ),
                            ActivityFeed(
                              scope: ActivityScope.self,
                              interactions: _activity,
                              userId: widget.userId,
                              nested: true,
                              nestedScrollActive: tabs.index == 1,
                            ),
                            _PublicList(
                              userId: widget.userId,
                              anime: true,
                              active: tabs.index == 2,
                              statusCounts: profile.animeStatusCounts,
                            ),
                            _PublicList(
                              userId: widget.userId,
                              anime: false,
                              active: tabs.index == 3,
                              statusCounts: profile.mangaStatusCounts,
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context, UserProfile profile) {
    final avatar = profile.avatarUrl ?? widget.avatar;
    final relationship = _relationship;
    final canFollow =
        _viewerId != null && _viewerId != widget.userId && relationship != null;
    final followsYou = canFollow && relationship.followsYou;
    final following = canFollow && relationship.isFollowing;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Row(
        children: [
          CircleAvatar(
            radius: 29,
            foregroundImage: avatar == null || avatar.isEmpty
                ? null
                : CachedNetworkImageProvider(avatar, maxWidth: 192),
            child: const Icon(LucideIcons.user),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile.name,
                  style: Theme.of(context).textTheme.titleLarge,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (followsYou)
                  Text(
                    'Follows you',
                    style: TextStyle(color: context.thadamColors.textMuted),
                  ),
              ],
            ),
          ),
          if (canFollow) ...[
            const SizedBox(width: 8),
            FilledButton.tonalIcon(
              onPressed: _changingFollow ? null : _toggleFollow,
              icon: _changingFollow
                  ? const ThadamSpinner(size: 16)
                  : Icon(
                      following ? LucideIcons.check : LucideIcons.user_plus,
                      size: 16,
                    ),
              label: Text(following ? 'Following' : 'Follow'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _overview(
    BuildContext context,
    UserProfile profile, {
    required bool active,
  }) {
    final theme = Theme.of(context).textTheme;
    final bio = (profile.about ?? '')
        .replaceAll(RegExp(r'~![\s\S]*?!~'), '[Spoiler hidden]')
        .replaceAll(RegExp(r'<[^>]*>'), '')
        .trim();
    return CustomScrollView(
      key: const PageStorageKey('public-profile-overview'),
      primary: active,
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverOverlapInjector(
          handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context),
        ),
        SliverPadding(
          padding: const EdgeInsets.all(16),
          sliver: SliverList.list(
            children: [
              if (bio.isNotEmpty) ...[
                Text('About', style: theme.titleMedium),
                const SizedBox(height: 6),
                LayoutBuilder(
                  builder: (context, constraints) {
                    const previewLines = 2;
                    final style = theme.bodyMedium?.copyWith(height: 1.5);
                    final preview = TextPainter(
                      text: TextSpan(text: bio, style: style),
                      textDirection: Directionality.of(context),
                      textScaler: MediaQuery.textScalerOf(context),
                      maxLines: previewLines,
                    )..layout(maxWidth: constraints.maxWidth);
                    final canExpand = preview.didExceedMaxLines;
                    preview.dispose();
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_bioExpanded)
                          SelectableText(bio, style: style)
                        else
                          Text(
                            bio,
                            style: style,
                            maxLines: previewLines,
                            overflow: TextOverflow.ellipsis,
                          ),
                        if (canExpand || _bioExpanded)
                          TextButton(
                            onPressed: () =>
                                setState(() => _bioExpanded = !_bioExpanded),
                            child: Text(_bioExpanded ? 'Close' : 'Show more'),
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 12),
              ],
              const SizedBox(height: 20),
              ProfileMediaSummaries(profile: profile),
              const SizedBox(height: 20),
              ProfileFavoritesSection(profile: profile),
              const SizedBox(height: 20),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final tab in UserConnections.values)
                    OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => UserConnectionsScreen(
                            userId: widget.userId,
                            initialTab: tab,
                          ),
                        ),
                      ),
                      icon: Icon(
                        tab == UserConnections.followers
                            ? LucideIcons.users
                            : LucideIcons.user_plus,
                        size: 17,
                      ),
                      label: Text(tab.label),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PublicList extends StatefulWidget {
  const _PublicList({
    required this.userId,
    required this.anime,
    required this.active,
    required this.statusCounts,
  });

  final int userId;
  final bool anime;
  final bool active;
  final Map<String, int>? statusCounts;

  @override
  State<_PublicList> createState() => _PublicListState();
}

class _PublicListState extends State<_PublicList>
    with
        AutomaticKeepAliveClientMixin<_PublicList>,
        SingleTickerProviderStateMixin {
  static const _statuses = [
    'ALL',
    'CURRENT',
    'PLANNING',
    'COMPLETED',
    'PAUSED',
    'DROPPED',
    'REPEATING',
  ];
  late final TabController _statusController;
  int _statusIndex = 0;
  bool _grid = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _statusController = TabController(length: _statuses.length, vsync: this)
      ..addListener(_onStatusChanged);
  }

  void _onStatusChanged() {
    final index = _statusController.index;
    if (_statusIndex != index) setState(() => _statusIndex = index);
  }

  @override
  void dispose() {
    _statusController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ListenableBuilder(
      listenable: SettingsManager(),
      builder: (context, _) => _buildList(context),
    );
  }

  Widget _buildList(BuildContext context) {
    final settings = SettingsManager();
    final type = widget.anime ? 'anime' : 'manga';
    final statusFilter = _statuses[_statusIndex];
    final controls = Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: ThadamIconToggle(
              first: (LucideIcons.layout_grid, 'Grid view'),
              second: (LucideIcons.list, 'List view'),
              firstSelected: _grid,
              onChanged: (grid) => setState(() => _grid = grid),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 0, 6),
          child: ThadamListTabBar(
            controller: _statusController,
            statuses: _statuses,
            counts: widget.statusCounts,
            statusLabels: {
              for (final status in _statuses)
                status: status == 'ALL'
                    ? 'All'
                    : listEntryStatusLabel(status, widget.anime),
            },
          ),
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final configuredColumns =
            SettingsManager().resolvedBrowseGridColumnCount;
        final columns = configuredColumns > 0 ? configuredColumns : 3;
        const spacing = 10.0;
        final cardWidth =
            (constraints.maxWidth - 32 - spacing * (columns - 1)) / columns;
        return UserPageList<PublicListItem>(
          key: PageStorageKey((widget.anime, statusFilter)),
          overlapHandle: NestedScrollView.sliverOverlapAbsorberHandleFor(
            context,
          ),
          nestedScrollActive: widget.active,
          header: controls,
          load: (page) => getIt<UserService>().fetchPublicList(
            userId: widget.userId,
            anime: widget.anime,
            page: page,
            status: statusFilter == 'ALL' ? null : statusFilter,
          ),
          idOf: (item) => item.media.id,
          isVisible: (item) => settings.allowsMedia(item.media.isAdult),
          emptyMessage: 'No $type entries found.',
          errorMessage:
              'Could not load this $type list. It may be private. Retry',
          gridDelegate: _grid
              ? SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  crossAxisSpacing: spacing,
                  mainAxisSpacing: 16,
                  mainAxisExtent:
                      cardWidth.clamp(1.0, double.infinity) /
                          BrowseMediaCard.posterRatio +
                      BrowseMediaCard.titleGap +
                      BrowseMediaCard.titleHeight(context),
                )
              : null,
          itemBuilder: (context, item) {
            final (:entry, :media, :thumbnail) = item;
            final total = widget.anime ? entry.episodes : entry.chapters;
            final unit = widget.anime ? 'Ep' : 'Ch';
            final progress = total == null
                ? '$unit ${entry.progress}'
                : '$unit ${entry.progress} / $total';
            void openDetail() => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    MediaDetailScreen(mediaId: media.id, initialItem: media),
              ),
            );
            if (_grid) {
              return BrowseMediaCard(
                key: ValueKey(media.id),
                item: media,
                listStatus: entry.status,
                countLabel: total != null || entry.progress > 0
                    ? progress
                    : null,
                onTap: openDetail,
              );
            }
            final status = listEntryStatusLabel(entry.status, widget.anime);
            final colors = context.thadamColors;
            final text = Theme.of(context).textTheme;
            final statusColor = colors.forStatus(entry.status);
            final image = thumbnail == null || thumbnail.isEmpty
                ? entry.coverImage
                : thumbnail;
            return Card(
              margin: EdgeInsets.zero,
              color: colors.surface,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: openDetail,
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 42,
                        height: 60,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: image.isEmpty
                              ? const Icon(LucideIcons.image)
                              : ThadamMediaImage(
                                  isAdult: media.isAdult,
                                  imageUrl: image,
                                  fit: BoxFit.cover,
                                  memCacheWidth:
                                      (42 *
                                              MediaQuery.devicePixelRatioOf(
                                                context,
                                              ))
                                          .ceil(),
                                  fadeInDuration: Duration.zero,
                                  fadeOutDuration: Duration.zero,
                                  errorWidget: (_, _, _) =>
                                      const Icon(LucideIcons.image),
                                ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              entry.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: text.titleSmall,
                            ),
                            const SizedBox(height: 4),
                            Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: status,
                                    style: TextStyle(color: statusColor),
                                  ),
                                  TextSpan(text: ' · $progress'),
                                ],
                              ),
                              style: text.bodySmall?.copyWith(
                                color: colors.textMuted,
                              ),
                            ),
                            if (total != null &&
                                total > 0 &&
                                entry.progress > 0) ...[
                              const SizedBox(height: 6),
                              LinearProgressIndicator(
                                value: (entry.progress / total).clamp(0.0, 1.0),
                                minHeight: 3,
                                borderRadius: BorderRadius.circular(6),
                                color: statusColor,
                                backgroundColor: statusColor.withValues(
                                  alpha: .18,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Icon(
                        LucideIcons.chevron_right,
                        size: 17,
                        color: colors.textMuted,
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
