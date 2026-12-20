import 'package:thadam/core/di/service_locator.dart';
import 'package:thadam/core/network/anilist_client.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/widgets/thadam_snack_bar.dart';
import 'package:thadam/core/widgets/design/thadam_refresh_indicator.dart';
import 'package:thadam/core/widgets/design/thadam_spinner.dart';
import 'package:thadam/features/activity/activity_card.dart';
import 'package:thadam/features/activity/activity_service.dart';
import 'package:thadam/features/activity/activity_thread_screen.dart';
import 'package:thadam/features/auth/services/auth_service.dart';
import 'package:thadam/features/detail/screens/media_detail_screen.dart';
import 'package:thadam/features/detail/widgets/entity_details.dart';
import 'package:thadam/features/home/models/home_models.dart';
import 'package:thadam/features/profile/screens/public_profile_screen.dart';
import 'package:thadam/features/settings/screens/accounts_settings_screen.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/core/widgets/design/thadam_media_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:url_launcher/url_launcher.dart';

import 'notification_feed_service.dart';

class NotificationFeedScreen extends StatelessWidget {
  const NotificationFeedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final client = getIt<AnilistClient>();
    return ListenableBuilder(
      listenable: getIt<AuthService>(),
      builder: (context, _) {
        final viewerId = client.viewerId;
        return Scaffold(
          appBar: AppBar(title: const Text('Notifications')),
          body: SafeArea(
            top: false,
            child: viewerId == null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'Connect AniList to view your notifications.',
                          ),
                          TextButton(
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const AccountsSettingsScreen(),
                              ),
                            ),
                            child: const Text('Connect AniList'),
                          ),
                        ],
                      ),
                    ),
                  )
                : _NoticeFeed(
                    key: ValueKey(viewerId),
                    client: client,
                    viewerId: viewerId,
                  ),
          ),
        );
      },
    );
  }
}

class _NoticeFeed extends StatefulWidget {
  const _NoticeFeed({super.key, required this.client, required this.viewerId});

  final AnilistClient client;
  final int viewerId;

  @override
  State<_NoticeFeed> createState() => _NoticeFeedState();
}

class _NoticeFeedState extends State<_NoticeFeed> {
  late final _service = NotificationFeedService(widget.client);
  late final _activity = ActivityInteractions(
    ActivityService(widget.client),
    widget.viewerId,
  );
  final _notices = <int, AniListNotice>{};
  final _scroll = ScrollController();
  NoticeFilter _filter = NoticeFilter.all;
  int _page = 0;
  int _request = 0;
  bool _hasMore = false;
  bool _loading = false;
  bool? _retryRefresh;

  @override
  void initState() {
    super.initState();
    _load(refresh: true);
  }

  @override
  void dispose() {
    _scroll.dispose();
    _activity.dispose();
    super.dispose();
  }

  void _select(NoticeFilter filter) {
    if (_filter == filter) return;
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() {
      _filter = filter;
      _notices.clear();
      _page = 0;
      _hasMore = false;
      _loading = false;
    });
    _load(refresh: true);
  }

  Future<void> _load({bool refresh = false}) async {
    if (_loading ||
        (!refresh && !_hasMore) ||
        widget.client.viewerId != widget.viewerId) {
      return;
    }
    final request = ++_request;
    final page = refresh ? 1 : _page + 1;
    setState(() {
      _loading = true;
      _retryRefresh = null;
    });
    bool isCurrent() =>
        mounted &&
        request == _request &&
        widget.client.viewerId == widget.viewerId;
    try {
      final result = await _service.fetchPage(_filter, page);
      if (!isCurrent()) return;
      setState(() {
        if (refresh) _notices.clear();
        for (final item in result.items) {
          _notices[item.id] = item;
        }
        _page = page;
        _hasMore = result.hasMore && result.items.isNotEmpty;
        _loading = false;
      });
    } catch (_) {
      if (!isCurrent()) return;
      setState(() {
        _retryRefresh = refresh;
        _loading = false;
      });
    }
  }

  void _openMedia(BuildContext context, MediaItem media) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            MediaDetailScreen(mediaId: media.id, initialItem: media),
      ),
    );
  }

  Future<void> _open(AniListNotice notice) async {
    if (notice.activityId case final id?) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => _NoticeActivity(id: id, interactions: _activity),
        ),
      );
      return;
    }
    if (notice.media case final media?) {
      _openMedia(context, media);
      return;
    }
    final entityId = notice.entityId;
    final entityKind = notice.entityKind;
    if (entityId != null && entityKind != null) {
      await EntityDetails.open(
        context,
        entityId,
        entityKind,
        fullPage: true,
        onOpenWork: _openMedia,
      );
      return;
    }
    if (notice.type == 'FOLLOWING') {
      if (notice.actorId case final id?) {
        await PublicProfileScreen.open(
          context,
          id,
          name: notice.actor,
          avatar: notice.avatar,
        );
        return;
      }
    }
    if (notice.webUrl case final url?) {
      try {
        if (await launchUrl(url, mode: LaunchMode.externalApplication)) return;
      } catch (_) {
        // Report both launcher errors and unavailable handlers below.
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          ThadamSnackBar(content: const Text('Could not open AniList.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: SettingsManager(),
      builder: (context, _) => _buildFeed(),
    );
  }

  Widget _buildFeed() {
    final settings = SettingsManager();
    final items = _notices.values
        .where((notice) {
          final media = notice.media;
          return media == null || settings.allowsMedia(media.isAdult);
        })
        .toList(growable: false);
    return Column(
      children: [
        SizedBox(
          height: 56,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              for (final filter in NoticeFilter.values)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: Center(
                    child: ChoiceChip(
                      label: Text(filter.label),
                      selected: _filter == filter,
                      onSelected: (_) => _select(filter),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: ThadamRefreshIndicator(
            onRefresh: () => _load(refresh: true),
            child: CustomScrollView(
              controller: _scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                if (items.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(child: _footer(empty: true)),
                  )
                else ...[
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
                    sliver: SliverList.separated(
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final item = items[index];
                        return _NoticeCard(
                          key: ValueKey(item.id),
                          notice: item,
                          onTap:
                              item.activityId != null ||
                                  item.media != null ||
                                  item.entityId != null ||
                                  (item.type == 'FOLLOWING' &&
                                      item.actorId != null) ||
                                  item.webUrl != null
                              ? () => _open(item)
                              : null,
                        );
                      },
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Center(child: _footer()),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _footer({bool empty = false}) {
    if (_loading) return const ThadamSpinner();
    if (_retryRefresh case final refresh?) {
      return TextButton(
        onPressed: () => _load(refresh: refresh),
        child: const Text('Could not load notifications. Retry'),
      );
    }
    if (_hasMore) {
      return OutlinedButton(
        onPressed: () => _load(),
        child: const Text('Load older notifications'),
      );
    }
    if (empty) return const Text('No notifications found.');
    return const SizedBox.shrink();
  }
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({super.key, required this.notice, this.onTap});

  final AniListNotice notice;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    final text = Theme.of(context).textTheme;
    final date = MaterialLocalizations.of(context);
    final icon = switch (notice.category) {
      NoticeFilter.likes => LucideIcons.heart,
      NoticeFilter.followed => LucideIcons.user_plus,
      NoticeFilter.airing => LucideIcons.calendar,
      NoticeFilter.forum => LucideIcons.messages_square,
      NoticeFilter.media => LucideIcons.book_open,
      NoticeFilter.submission => LucideIcons.file_text,
      NoticeFilter.all => LucideIcons.activity,
    };
    final cover = notice.media?.coverImage;
    final image = cover != null && cover.isNotEmpty ? cover : notice.avatar;
    final thumbnail = image == null
        ? null
        : ThadamMediaImage(
            isAdult: notice.media?.isAdult,
            imageUrl: image,
            fit: BoxFit.cover,
            memCacheWidth: 120,
            errorWidget: (_, _, _) =>
                Icon(icon, size: 18, color: colors.accent),
          );
    return Card(
      margin: EdgeInsets.zero,
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 38,
                height: cover == null || cover.isEmpty ? 38 : 54,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: ColoredBox(
                    color: colors.surfaceRaised,
                    child:
                        thumbnail ?? Icon(icon, size: 18, color: colors.accent),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(notice.title, style: text.titleSmall),
                    for (final detail in notice.details)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(detail, style: text.bodyMedium),
                      ),
                    if (notice.note case final note?)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(note, style: text.bodySmall),
                      ),
                    const SizedBox(height: 6),
                    Text(
                      '${date.formatShortDate(notice.createdAt)} · '
                      '${date.formatTimeOfDay(TimeOfDay.fromDateTime(notice.createdAt))}',
                      style: text.bodySmall?.copyWith(color: colors.textMuted),
                    ),
                  ],
                ),
              ),
              if (onTap != null)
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
  }
}

class _NoticeActivity extends StatefulWidget {
  const _NoticeActivity({required this.id, required this.interactions});

  final int id;
  final ActivityInteractions interactions;

  @override
  State<_NoticeActivity> createState() => _NoticeActivityState();
}

class _NoticeActivityState extends State<_NoticeActivity> {
  late Future<ActivityPost> _post = _load();

  Future<ActivityPost> _load() {
    if (!widget.interactions.canInteract) {
      return Future.error(StateError('The AniList account changed.'));
    }
    return widget.interactions.service.fetchPost(widget.id);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: getIt<AuthService>(),
      builder: (context, _) => FutureBuilder<ActivityPost>(
        future: _post,
        builder: (context, snapshot) {
          final current = widget.interactions.canInteract;
          final post = snapshot.data;
          if (current && post != null) {
            return ActivityThreadScreen(
              post: post,
              interactions: widget.interactions,
            );
          }
          return Scaffold(
            appBar: AppBar(title: const Text('Activity replies')),
            body: Center(
              child: !current
                  ? const Text(
                      'Go back to load notifications for this account.',
                    )
                  : snapshot.hasError
                  ? TextButton(
                      onPressed: () => setState(() => _post = _load()),
                      child: const Text('Could not open activity. Retry'),
                    )
                  : const ThadamSpinner(),
            ),
          );
        },
      ),
    );
  }
}
