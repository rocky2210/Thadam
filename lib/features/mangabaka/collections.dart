part of 'shell.dart';

Future<void> _createList(
  BuildContext context,
  Future<void> Function() reload,
) async {
  String name = '';
  bool private = false;
  final accepted = await showDialog<bool>(
    context: context,
    animationStyle: context.thadamAnimationStyle,
    builder: (ctx) => StatefulBuilder(
      builder: (context, update) => AlertDialog(
        title: const Text('New list'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              autofocus: true,
              decoration: const InputDecoration(labelText: 'List name'),
              maxLength: 255,
              onChanged: (v) => name = v.trim(),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Private'),
              value: private,
              onChanged: (v) => update(() => private = v),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              if (name.isNotEmpty) Navigator.pop(ctx, true);
            },
            child: const Text('Create'),
          ),
        ],
      ),
    ),
  );
  if (accepted != true || !context.mounted) return;
  try {
    await mangaBaka.request(
      '/v2/my/library/lists',
      method: 'POST',
      body: {'name': name, 'is_private': private},
    );
    if (context.mounted) await reload();
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(problem(e))));
    }
  }
}

class _Lists extends StatefulWidget {
  const _Lists(this.store);
  final _LibraryStore store;
  @override
  State<_Lists> createState() => _ListsState();
}

class _ListsState extends State<_Lists> {
  late Future<List<Json>> lists = mangaBaka.lists();
  Future<void> reload() async {
    setState(() {
      lists = mangaBaka.lists();
    });
    try {
      await lists;
    } catch (_) {
      /* FutureBuilder renders the retry action. */
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Json>>(
    future: lists,
    builder: (context, snapshot) {
      if (snapshot.hasData) {
        return _Catalog(
          store: widget.store,
          lists: snapshot.requireData,
          reloadLists: reload,
        );
      }
      return Scaffold(
        backgroundColor: context.thadamColors.background,
        appBar: _bar(context, 'My Lists'),
        body: snapshot.hasError
            ? _retry(snapshot.error, reload)
            : const Center(child: ThadamSpinner()),
      );
    },
  );
}

Widget _stackCovers(Json stack, {bool large = false}) {
  final urls = rows(
    stack['covers'],
  ).map(_cover).where((url) => url.isNotEmpty).take(large ? 3 : 2).toList();
  return ThadamMediaCover(
    isAdult: _adult(stack),
    child: StackCoverGroup(anime: false, covers: urls, large: large),
  );
}

class _Stacks extends StatefulWidget {
  const _Stacks();
  @override
  State<_Stacks> createState() => _StacksState();
}

class _StacksState extends State<_Stacks> {
  static const groups = {
    '': 'Created',
    '/saved': 'Saved',
    '/followed': 'Following',
  };
  final search = TextEditingController();
  final focus = FocusNode();
  bool searching = false;
  @override
  void dispose() {
    search.dispose();
    focus.dispose();
    super.dispose();
  }

  Future<List<Json>> load(String suffix) async {
    final result = <Json>[];
    final session = mangaBaka.generation;
    for (var page = 1; mounted && session == mangaBaka.generation; page++) {
      final response = await mangaBaka.request(
        '/v2/my/stacks$suffix',
        query: {..._ratings, 'page': '$page', 'limit': '50'},
      );
      final batch = rows(response['data']);
      result.addAll(batch.where(_allowed));
      if (response['pagination']?['next'] == null || batch.isEmpty) break;
    }
    return result;
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
    animationDuration: context.thadamColors.minimal
        ? Duration.zero
        : kTabScrollDuration,
    length: groups.length,
    child: Builder(
      builder: (context) => Scaffold(
        backgroundColor: context.thadamColors.background,
        appBar: _bar(context, 'My Stacks', [
          IconButton(
            tooltip: searching ? 'Close search' : 'Search stacks',
            icon: Icon(searching ? LucideIcons.x : LucideIcons.search),
            onPressed: () {
              setState(() => searching = !searching);
              if (searching) {
                focus.requestFocus();
              } else {
                search.clear();
                focus.unfocus();
              }
            },
          ),
        ]),
        body: Column(
          children: [
            if (searching)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: ThadamSearchField(
                  controller: search,
                  focusNode: focus,
                  hint: 'Search stacks',
                  onChanged: (_) => setState(() {}),
                  onClear: () => setState(search.clear),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 0, 12),
              child: ThadamListTabBar(
                controller: DefaultTabController.of(context),
                statuses: groups.keys.toList(),
                statusLabels: groups,
                icons: const {
                  '': LucideIcons.layers,
                  '/saved': LucideIcons.bookmark,
                  '/followed': LucideIcons.users,
                },
                tints: {
                  for (final key in groups.keys)
                    key: context.thadamColors.accent,
                },
              ),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  for (final suffix in groups.keys)
                    ValueListenableBuilder(
                      valueListenable: mangaBaka.stackRevisions,
                      builder: (context, version, _) => _Load(
                        key: ValueKey((
                          suffix,
                          switch (suffix) {
                            '/saved' => version.saved,
                            '/followed' => version.followed,
                            _ => 0,
                          },
                        )),
                        () => load(suffix),
                        (stacks, refresh) {
                          final query = search.text.trim().toLowerCase();
                          final visible = stacks
                              .where(
                                (s) =>
                                    "${s['title']} ${s['owner']?['username'] ?? ''}"
                                        .toLowerCase()
                                        .contains(query),
                              )
                              .toList();
                          return ThadamRefreshIndicator(
                            onRefresh: refresh,
                            child: ListView.separated(
                              physics: const AlwaysScrollableScrollPhysics(),
                              keyboardDismissBehavior:
                                  ScrollViewKeyboardDismissBehavior.onDrag,
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
                              itemCount: visible.isEmpty ? 1 : visible.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (context, index) {
                                if (visible.isEmpty) {
                                  return Padding(
                                    padding: const EdgeInsets.all(24),
                                    child: Text(
                                      query.isEmpty
                                          ? 'No stacks yet.'
                                          : 'No matching stacks.',
                                      textAlign: TextAlign.center,
                                    ),
                                  );
                                }
                                final stack = visible[index];
                                return _stackTile(
                                  context,
                                  stack,
                                  owned: suffix.isEmpty,
                                );
                              },
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _stackTile(BuildContext context, Json stack, {bool owned = false}) {
  final owner = stack['owner']?['username'];
  final count = stack['entry_count'];
  return StackSummaryCard(
    title: stack['title'],
    preview: _stackCovers(stack),
    subtitle: [
      if (owner != null) '@$owner',
      "$count ${count == 1 ? 'title' : 'titles'}",
      if (stack['visibility'] != null) stack['visibility'],
    ].join(' · '),
    onTap: () => _open(context, _StackDetails(stack, owned)),
  );
}

class _StackDetails extends StatefulWidget {
  final Json stack;
  final bool owned;
  const _StackDetails(this.stack, this.owned);
  @override
  State<_StackDetails> createState() => _StackDetailsState();
}

class _StackDetailsState extends State<_StackDetails> {
  Json get stack => widget.stack;
  bool get owned => widget.owned;
  bool grid = SettingsManager().resolvedBrowseListStyle.isGrid;
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.thadamColors.background,
    appBar: _bar(context, 'Stack details', [
      if (stack['canonical_url'] != null)
        IconButton(
          tooltip: 'Open on MangaBaka',
          icon: const Icon(LucideIcons.external_link),
          onPressed: () => _link(stack['canonical_url']),
        ),
    ]),
    body: _Load(
      () => mangaBaka.data("/v2/${owned ? 'my/' : ''}stacks/${stack['id']}"),
      (data, reload) {
        final entries = rows(
          data['entries'],
        ).where((e) => e['series'] != null && _allowed(e['series'])).toList();
        return ThadamRefreshIndicator(
          onRefresh: reload,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: _padding,
                sliver: SliverMainAxisGroup(
                  slivers: [
                    SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Color.lerp(
                                context.thadamColors.surface,
                                context.thadamColors.accent,
                                .10,
                              ),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: context.thadamColors.border,
                              ),
                            ),
                            child: Row(
                              children: [
                                Flexible(
                                  child: _stackCovers(data, large: true),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        data['title'],
                                        style: Theme.of(
                                          context,
                                        ).textTheme.titleLarge,
                                      ),
                                      if (data['owner']?['username'] != null)
                                        Text(
                                          "@${data['owner']['username']}",
                                          style: Theme.of(
                                            context,
                                          ).textTheme.bodySmall,
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          if (data['visibility'] != 'draft')
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: ListenableBuilder(
                                listenable: mangaBaka,
                                builder: (context, _) => _StackActions(
                                  data,
                                  key: ValueKey((data, mangaBaka.generation)),
                                ),
                              ),
                            ),
                          if (entries.isNotEmpty) _StackFormats(entries),
                          if (data['description'] != null)
                            _markdown(data['description']),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Row(
                              children: [
                                Expanded(
                                  child: _heading(
                                    context,
                                    entries.length == 1
                                        ? '1 title'
                                        : '${entries.length} titles',
                                  ),
                                ),
                                if (entries.isNotEmpty)
                                  ThadamIconToggle(
                                    first: (
                                      LucideIcons.layout_grid,
                                      'Grid view',
                                    ),
                                    second: (LucideIcons.list, 'List view'),
                                    firstSelected: grid,
                                    onChanged: (v) => setState(() => grid = v),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (grid)
                      _FeedGrid(
                        entries,
                        showNotes: entries.any((e) => e['note'] != null),
                      )
                    else
                      SliverList.builder(
                        itemCount: entries.length,
                        itemBuilder: (context, i) =>
                            _card(context, entries[i], grid: false),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}

class _StackFormats extends StatelessWidget {
  const _StackFormats(this.entries);
  final List<Json> entries;

  static const palette = {
    'manhwa': Color(0xFFDB5925),
    'manhua': Color(0xFF199E78),
    'other': Color(0xFF728187),
    'manga': Color(0xFF388AE4),
    'novel': Color(0xFF987DFF),
    'oel': Color(0xFFE6AA4B),
  };

  @override
  Widget build(BuildContext context) {
    final counts = <String, int>{};
    for (final entry in entries) {
      final type = entry['series']['type'] as String?;
      final key = type != null && palette.containsKey(type) ? type : 'other';
      counts.update(key, (n) => n + 1, ifAbsent: () => 1);
    }
    final formats = counts.keys.toList()
      ..sort((a, b) {
        final byCount = counts[b]!.compareTo(counts[a]!);
        return byCount == 0 ? a.compareTo(b) : byCount;
      });
    final colors = context.thadamColors;
    Widget legend(String format) {
      final count = counts[format]!;
      final percent = (count * 100 / entries.length).round();
      final label = _formats[format]!;
      return Tooltip(
        message: "$count ${count == 1 ? 'title' : 'titles'}",
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: palette[format],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: AppTypography.sans(color: colors.text, fontSize: 13),
            ),
            const SizedBox(width: 6),
            Text(
              percent == 0 ? '<1%' : '$percent%',
              style: AppTypography.sans(color: colors.textMuted, fontSize: 12),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: SizedBox(
              height: 10,
              child: Row(
                spacing: 2,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final format in formats)
                    Expanded(
                      flex: counts[format]!,
                      child: ColoredBox(color: palette[format]!),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            children: [for (final format in formats) legend(format)],
          ),
        ],
      ),
    );
  }
}

class _Profile extends StatefulWidget {
  const _Profile(this.store);
  final _LibraryStore store;
  @override
  State<_Profile> createState() => _ProfileState();
}

class _ProfileState extends State<_Profile> {
  Json? user;
  Object? error;
  bool loading = false;
  @override
  void initState() {
    super.initState();
    if (mangaBaka.connected) {
      widget.store.ensureLoaded();
      refresh(force: false);
    }
  }

  Future<void> refresh({bool force = true}) async {
    if (!mangaBaka.connected || loading) return;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final profile = await mangaBaka.fullProfile(refresh: force);
      if (mounted) user = profile;
    } catch (e) {
      error = e;
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = user;
    final banner = object(data?['banner']);
    final url = banner['cropped_url'] ?? banner['url'];
    final rating = object(banner['series'] ?? banner);
    final username = data?['preferred_username'];
    final name = data?['nickname'] ?? username ?? 'MangaBaka';
    final bio = data?['bio'] as String?;
    return ProfileLayout(
      provider: AppServiceProvider.mangabaka,
      connected: mangaBaka.connected,
      loading: loading,
      onRefresh: () async {
        if (!mangaBaka.connected) return;
        await Future.wait([refresh(), widget.store.refresh()]);
      },
      children: [
        if (error != null) _retry(error, refresh),
        if (data != null) ...[
          ProfileIdentity(
            provider: 'MangaBaka',
            name: name,
            handle: username == null || username == name ? null : '@$username',
            avatarUrl: data['picture'],
            banner: url == null || !_allowed(rating)
                ? null
                : ThadamMediaImage(
                    imageUrl: url,
                    isAdult: _adult(rating),
                    height: 130,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorWidget: (_, _, _) => const SizedBox.shrink(),
                  ),
          ),
          if (bio != null && bio.trim().isNotEmpty)
            ProfileBio(bio, expanded: _markdown(bio)),
        ],
        if (mangaBaka.connected) ...[
          const SizedBox(height: 16),
          ProfileShortcutGrid(
            shortcuts: [
              (
                LucideIcons.list,
                'My Lists',
                'Organize your library',
                _Lists(widget.store),
              ),
              (
                LucideIcons.layers,
                'My Stacks',
                'Your manga stacks',
                const _Stacks(),
              ),
              (
                LucideIcons.activity,
                'Activity',
                'Your recent updates',
                _FeedPage(_SeriesSection.activity, profile: data),
              ),
              (LucideIcons.newspaper, 'News', 'Manga news', const _NewsPage()),
            ],
          ),
          const SizedBox(height: 16),
          ListenableBuilder(
            listenable: widget.store,
            builder: (context, _) {
              if (widget.store.error != null) {
                return _retry(widget.store.error, widget.store.refresh);
              }
              if (!widget.store.ready) {
                return const Center(child: ThadamSpinner());
              }
              return Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                child: Column(
                  children: [
                    _LibrarySummary(widget.store.entries),
                    const SizedBox(height: 20),
                    ProfileStatisticsLink(
                      label: 'Library',
                      pages: () {
                        final stats = LibraryStatistics();
                        for (final row in widget.store.entries) {
                          final entry = object(row['entry']);
                          final series = object(row['series']);
                          if (!_allowed(series)) continue;
                          stats.add(
                            status: entry['state'] ?? 'Unknown',
                            group: _formats[series['type']] ?? 'Other',
                            score: ((entry['rating'] as num?) ?? 0) / 10,
                            progress: entry['progress_chapter'] ?? 0,
                            volumes: entry['progress_volume'] ?? 0,
                          );
                        }
                        return {
                          'Library': LibraryBreakdown(
                            data: stats,
                            icon: LucideIcons.book_open,
                            reading: true,
                            labels: _states,
                            colorKeys: _cardStates,
                          ),
                        };
                      },
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ],
    );
  }
}

double _stackHeight(BuildContext context) =>
    148 + MediaQuery.textScalerOf(context).scale(14) * 4.6;

Widget _stackCard(BuildContext context, Json stack) {
  final colors = context.thadamColors;
  final owner = stack['owner']?['username'];
  final count = stack['entry_count'];
  return ThadamTappable(
    onTap: () => _open(context, _StackDetails(stack, false)),
    child: Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: _stackCovers(stack, large: true),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            stack['title'],
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 3),
          Text(
            [
              "$count ${count == 1 ? 'title' : 'titles'}",
              if (owner != null) '@$owner',
            ].join(' · '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.sans(color: colors.textMuted, fontSize: 12),
          ),
        ],
      ),
    ),
  );
}

class _LibrarySummary extends StatelessWidget {
  const _LibrarySummary(this.entries);
  final List<Json> entries;

  @override
  Widget build(BuildContext context) {
    num chapters = 0, volumes = 0;
    int rated = 0, sum = 0, squares = 0;
    for (final row in entries) {
      final entry = object(row['entry']);
      chapters += entry['progress_chapter'] as num? ?? 0;
      volumes += entry['progress_volume'] as num? ?? 0;
      final score = (entry['rating'] as num?)?.toInt() ?? 0;
      if (score > 0) {
        rated++;
        sum += score;
        squares += score * score;
      }
    }
    final mean = rated == 0 ? null : sum / rated;
    final deviation = mean == null
        ? null
        : math.sqrt(math.max(0, squares / rated - mean * mean));
    String format(num value) {
      final rounded = double.parse(value.toStringAsFixed(2));
      if (rounded == rounded.truncate()) {
        return MaterialLocalizations.of(
          context,
        ).formatDecimal(rounded.truncate());
      }
      return rounded.toString();
    }

    return ProfileMediaSummaryCard(
      title: 'Library',
      icon: LucideIcons.book_open,
      count: entries.length,
      mean: mean,
      metrics: [
        ('Chapters', format(chapters)),
        ('Volumes', format(volumes)),
        (
          'Std. dev.',
          deviation == null ? '—' : (deviation / 10).toStringAsFixed(1),
        ),
      ],
    );
  }
}
