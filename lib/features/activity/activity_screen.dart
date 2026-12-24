import 'package:thadam/core/di/service_locator.dart';
import 'package:thadam/core/network/anilist_client.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/widgets/thadam_snack_bar.dart';
import 'package:thadam/core/widgets/design/thadam_refresh_indicator.dart';
import 'package:thadam/core/widgets/design/thadam_spinner.dart';
import 'package:thadam/features/auth/services/auth_service.dart';
import 'package:thadam/features/settings/screens/accounts_settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:thadam/core/settings/settings_manager.dart';

import 'activity_card.dart';
import 'activity_service.dart';
import 'activity_thread_screen.dart';

class ActivityScreen extends StatelessWidget {
  const ActivityScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = getIt<AuthService>();
    final client = getIt<AnilistClient>();
    return ListenableBuilder(
      listenable: auth,
      builder: (context, _) =>
          _ActivityTabs(key: ValueKey(client.viewerId), client: client),
    );
  }
}

class _ActivityTabs extends StatefulWidget {
  const _ActivityTabs({super.key, required this.client});

  final AnilistClient client;

  @override
  State<_ActivityTabs> createState() => _ActivityTabsState();
}

class _ActivityTabsState extends State<_ActivityTabs> {
  late final _service = ActivityService(widget.client);
  late final _interactions = ActivityInteractions(_service, _service.viewerId);

  @override
  void dispose() {
    _interactions.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    return DefaultTabController(
      length: ActivityScope.values.length,
      initialIndex: _interactions.viewerId == null
          ? ActivityScope.global.index
          : 0,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Activity'),
          bottom: TabBar(
            labelColor: colors.accent,
            indicatorColor: colors.accent,
            unselectedLabelColor: colors.textMuted,
            tabs: [
              for (final scope in ActivityScope.values) Tab(text: scope.label),
            ],
          ),
        ),
        body: SafeArea(
          top: false,
          child: TabBarView(
            children: [
              for (final scope in ActivityScope.values)
                ActivityFeed(scope: scope, interactions: _interactions),
            ],
          ),
        ),
      ),
    );
  }
}

class ActivityFeed extends StatefulWidget {
  const ActivityFeed({
    super.key,
    required this.scope,
    required this.interactions,
    this.userId,
    this.nested = false,
    this.nestedScrollActive = true,
  });

  final ActivityScope scope;
  final ActivityInteractions interactions;
  final int? userId;
  final bool nested;
  final bool nestedScrollActive;

  @override
  State<ActivityFeed> createState() => _ActivityFeedState();
}

class _ActivityFeedState extends State<ActivityFeed>
    with AutomaticKeepAliveClientMixin<ActivityFeed> {
  final _posts = <int, ActivityPost>{};
  final _scroll = ScrollController();
  ActivityFilter _filter = ActivityFilter.all;
  int _page = 0;
  int _request = 0;
  bool _hasMore = true;
  bool _loading = false;
  bool _failed = false;
  bool _unlikedOnly = false;

  bool get _canFilterUnliked =>
      widget.userId == null &&
      widget.scope != ActivityScope.global &&
      widget.interactions.canInteract;

  bool get _available =>
      widget.userId != null ||
      widget.scope == ActivityScope.global ||
      widget.interactions.canInteract;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    if (_available) _load(refresh: true);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _chooseFilter(ActivityFilter next) {
    if (next == _filter) return;
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() {
      _filter = next;
      _posts.clear();
      _page = 0;
      _loading = false;
    });
    _load(refresh: true);
  }

  Future<void> _load({bool refresh = false}) async {
    if (!_available || _loading || (!refresh && !_hasMore)) return;
    final request = ++_request;
    final page = refresh ? 1 : _page + 1;
    final actions = widget.interactions;
    setState(() {
      _loading = true;
      _failed = false;
    });

    try {
      final result = await actions.service.fetchFeed(
        widget.scope,
        _filter,
        page,
        userId: widget.userId,
      );
      if (!mounted ||
          request != _request ||
          actions.service.viewerId != actions.viewerId) {
        return;
      }
      setState(() {
        if (refresh) _posts.clear();
        for (final post in result.items) {
          if (!post.isPrivate ||
              (widget.scope == ActivityScope.self && widget.userId == null)) {
            _posts[post.id] = post;
          }
        }
        _page = page;
        _hasMore = result.hasMore;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || request != _request) return;
      setState(() {
        _loading = false;
        _failed = !refresh || _posts.isEmpty;
      });
      if (refresh && _posts.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          ThadamSnackBar(content: const Text('Could not refresh activity.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (!_available) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Connect AniList to see your ${widget.scope.label.toLowerCase()} activity.',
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
      );
    }

    return ListenableBuilder(
      listenable: Listenable.merge([
        SettingsManager(),
        if (_unlikedOnly) widget.interactions,
      ]),
      builder: (context, _) => _buildFeed(context),
    );
  }

  Widget _buildFeed(BuildContext context) {
    final actions = widget.interactions;
    final settings = SettingsManager();
    final colors = context.thadamColors;
    final selectedLabel =
        ChipTheme.of(
          context,
        ).secondaryLabelStyle?.copyWith(color: colors.onAccent) ??
        TextStyle(color: colors.onAccent);
    final items = [
      for (final post in _posts.values)
        if ((post.media == null || settings.allowsMedia(post.media!.isAdult)) &&
            (!_unlikedOnly || !actions.likeOf(post.id, false, post.like).liked))
          post,
    ];
    final filters = SizedBox(
      height: 56,
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        children: [
          if (_canFilterUnliked)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: Center(
                child: FilterChip(
                  label: const Text('Unliked'),
                  selected: _unlikedOnly,
                  selectedColor: colors.accent,
                  checkmarkColor: colors.onAccent,
                  labelStyle: _unlikedOnly ? selectedLabel : null,
                  onSelected: (selected) {
                    if (_scroll.hasClients) _scroll.jumpTo(0);
                    setState(() => _unlikedOnly = selected);
                  },
                ),
              ),
            ),
          for (final filter in ActivityFilter.values)
            if (filter != ActivityFilter.messages ||
                widget.scope == ActivityScope.self)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: Center(
                  child: ChoiceChip(
                    label: Text(filter.label(widget.scope)),
                    selected: filter == _filter,
                    selectedColor: colors.accent,
                    checkmarkColor: colors.onAccent,
                    labelStyle: filter == _filter ? selectedLabel : null,
                    onSelected: (_) => _chooseFilter(filter),
                  ),
                ),
              ),
        ],
      ),
    );
    final scrollView = ThadamRefreshIndicator(
      onRefresh: () => _load(refresh: true),
      child: CustomScrollView(
        controller: widget.nested ? null : _scroll,
        primary: widget.nested && widget.nestedScrollActive,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          if (widget.nested) ...[
            SliverOverlapInjector(
              handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context),
            ),
            SliverToBoxAdapter(child: filters),
          ],
          if (items.isNotEmpty)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
              sliver: SliverList.separated(
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) => ActivityCard(
                  key: ValueKey(items[index].id),
                  post: items[index],
                  interactions: widget.interactions,
                  openReplies: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ActivityThreadScreen(
                        post: items[index],
                        interactions: widget.interactions,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          if (items.isEmpty && (_page == 0 || !_hasMore))
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: _loading
                    ? const ThadamSpinner()
                    : _failed
                    ? TextButton(
                        onPressed: () => _load(refresh: true),
                        child: const Text('Could not load activity. Retry'),
                      )
                    : Text(
                        _unlikedOnly
                            ? 'No unliked activity found.'
                            : 'No activity found.',
                      ),
              ),
            )
          else
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Center(
                  child: _loading
                      ? const ThadamSpinner()
                      : _hasMore || _failed
                      ? Column(
                          children: [
                            if (_unlikedOnly && items.isEmpty && !_failed)
                              const Padding(
                                padding: EdgeInsets.only(bottom: 8),
                                child: Text(
                                  'No unliked activity in the loaded results.',
                                ),
                              ),
                            OutlinedButton(
                              onPressed: () => _load(),
                              child: Text(
                                _failed ? 'Retry' : 'Load older activity',
                              ),
                            ),
                          ],
                        )
                      : const SizedBox.shrink(),
                ),
              ),
            ),
        ],
      ),
    );
    return widget.nested
        ? scrollView
        : Column(
            children: [
              filters,
              Expanded(child: scrollView),
            ],
          );
  }
}
