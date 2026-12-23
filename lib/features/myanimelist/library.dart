part of 'shell.dart';

Map<String, String> _states(bool anime) => {
  'CURRENT': anime ? 'Watching' : 'Reading',
  'PLANNING': anime ? 'Plan to watch' : 'Plan to read',
  'COMPLETED': 'Completed',
  'PAUSED': 'On hold',
  'DROPPED': 'Dropped',
  'REPEATING': anime ? 'Rewatching' : 'Rereading',
};
String _status(Json entry, bool anime) {
  if (entry[anime ? 'is_rewatching' : 'is_rereading'] == true) {
    return 'REPEATING';
  }
  return switch (entry['status']) {
    'completed' => 'COMPLETED',
    'on_hold' => 'PAUSED',
    'dropped' => 'DROPPED',
    'plan_to_watch' || 'plan_to_read' => 'PLANNING',
    _ => 'CURRENT',
  };
}

String _remoteStatus(String state, bool anime) => switch (state) {
  'COMPLETED' => 'completed',
  'PAUSED' => 'on_hold',
  'DROPPED' => 'dropped',
  'PLANNING' => anime ? 'plan_to_watch' : 'plan_to_read',
  _ => anime ? 'watching' : 'reading',
};
int _progress(Json entry, bool anime) =>
    (anime
            ? entry['num_episodes_watched'] ??
                  entry['num_watched_episodes'] ??
                  0
            : entry['num_chapters_read'] ?? 0)
        as int;
String _progressField(bool anime) =>
    anime ? 'num_watched_episodes' : 'num_chapters_read';

class _Library extends StatefulWidget {
  const _Library({super.key, required this.initialAnime});
  final bool initialAnime;
  @override
  State<_Library> createState() => _LibraryState();
}

class _LibraryState extends State<_Library>
    with SingleTickerProviderStateMixin {
  late bool anime = widget.initialAnime;
  bool searching = false;
  final _filtersByType = <bool, _Choices>{true: {}, false: {}};
  _Choices get filters => _filtersByType[anime]!;
  bool? grid, minimalGrid;
  final search = TextEditingController();
  final updates = <String>{};
  late int lastInitial = initial;
  @override
  void initState() {
    super.initState();
    lastInitial = initial;
    SettingsManager().addListener(syncDefault);
  }

  void syncDefault() {
    if (lastInitial != initial) {
      lastInitial = initial;
      tabs.index = lastInitial;
    }
  }

  late final tabs = ThadamTabController(
    length: 7,
    vsync: this,
    initialIndex: initial,
  );
  int get initial {
    final settings = SettingsManager();
    final status = anime ? settings.animeDefaultTab : settings.mangaDefaultTab;
    return ['ALL', ..._states(anime).keys].indexOf(status).clamp(0, 6);
  }

  @override
  void dispose() {
    SettingsManager().removeListener(syncDefault);
    search.dispose();
    tabs.dispose();
    super.dispose();
  }

  Future<void> change(MediaItem item, {bool quick = false}) async {
    final isAnime = item.type == 'ANIME';
    final kind = _kind(isAnime);
    final key = '$kind/${item.id}';
    if (!updates.add(key)) return;
    try {
      final entry = await malClient.entry(kind, item.id);
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      if (quick &&
          entry != null &&
          ['CURRENT', 'REPEATING'].contains(_status(entry, isAnime))) {
        final previous = _progress(entry, isAnime);
        final total = isAnime ? item.episodes : item.chapters;
        final complete = total != null && total > 0 && previous + 1 >= total;
        final next = complete && previous >= total ? previous : previous + 1;
        final saved = await malClient.save(kind, item.id, {
          _progressField(isAnime): '$next',
          if (complete) ...{
            'status': 'completed',
            (isAnime ? 'is_rewatching' : 'is_rereading'): 'false',
          },
        });
        if (mounted) {
          if (complete && saved?['status'] == 'completed') {
            showThadamConfetti(context);
          }
          _toast(
            context,
            "${item.title} · ${isAnime ? 'Episode' : 'Chapter'} $next updated",
          );
        }
      } else {
        await _edit(context, item, entry);
      }
    } catch (e) {
      if (mounted) _toast(context, problem(e));
    } finally {
      updates.remove(key);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = SettingsManager();
    final preferred = anime
        ? settings.resolvedAnimeListStyle
        : settings.resolvedMangaListStyle;
    final useGrid = (context.thadamColors.minimal ? minimalGrid : grid) ?? preferred.isGrid;
    final style = useGrid == preferred.isGrid
        ? preferred
        : useGrid
        ? AppListStyle.compactGrid
        : AppListStyle.compact;
    final labels = {'ALL': 'All', ..._states(anime)};
    return Scaffold(
      backgroundColor: context.thadamColors.background,
      appBar: _bar(context, 'My List', [
        if (malClient.connected)
          _filterButton(context, filters, () async {
            final type = anime;
            final result = await _filters(
              context,
              type,
              filters,
              library: true,
            );
            if (mounted && result != null) {
              setState(() => _filtersByType[type] = result);
            }
          }),
        if (malClient.connected)
          IconButton(
            tooltip: 'Search library',
            icon: Icon(searching ? LucideIcons.x : LucideIcons.search),
            onPressed: () => setState(() {
              searching = !searching;
              search.clear();
            }),
          ),
      ]),
      body: !malClient.connected
          ? _connect(context)
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _styleToggle(
                        useGrid,
                        (v) => setState(() {
                          if (context.thadamColors.minimal) {
                            minimalGrid = v;
                          } else {
                            grid = v;
                          }
                        }),
                      ),
                      _typeToggle(
                        anime,
                        (v) => setState(() {
                          anime = v;
                          if (context.thadamColors.minimal) {
                            minimalGrid = null;
                          } else {
                            grid = null;
                          }
                          lastInitial = initial;
                          tabs.index = initial;
                        }),
                      ),
                    ],
                  ),
                ),
                if (searching)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: ThadamSearchField(
                      controller: search,
                      hint: 'Search library',
                      onChanged: (_) => setState(() {}),
                      onClear: () => setState(search.clear),
                    ),
                  ),
                Expanded(
                  child: ValueListenableBuilder(
                    valueListenable: malClient.changes,
                    builder: (context, _, _) => FutureBuilder<List<Json>>(
                      key: ValueKey(anime),
                      future: malClient.library(anime),
                      builder: (context, snapshot) {
                        Future<void> refresh() async {
                          final future = malClient.library(
                            anime,
                            refresh: true,
                          );
                          setState(() {});
                          try {
                            await future;
                          } catch (_) {
                            /* FutureBuilder displays the failure. */
                          }
                        }

                        if (snapshot.hasError) {
                          return _retry(snapshot.error, refresh);
                        }
                        if (!snapshot.hasData) {
                          return const Center(child: ThadamSpinner());
                        }
                        final groups = {
                          for (final k in labels.keys) k: <Json>[],
                        };
                        final q = search.text.trim().toLowerCase();
                        for (final row in _sortedLibrary(
                          snapshot.requireData,
                          anime,
                          filters,
                        )) {
                          final item = _item(row['node'], anime);
                          if (!settings.allowsMedia(item.isAdult) ||
                              !item.title.toLowerCase().contains(q)) {
                            continue;
                          }
                          groups['ALL']!.add(row);
                          groups[_status(object(row['list_status']), anime)]!
                              .add(row);
                        }
                        return Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(left: 16),
                              child: ThadamListTabBar(
                                controller: tabs,
                                statuses: labels.keys.toList(),
                                statusLabels: labels,
                                counts: groups.map(
                                  (key, list) => MapEntry(key, list.length),
                                ),
                              ),
                            ),
                            Expanded(
                              child: TabBarView(
                                controller: tabs,
                                children: [
                                  for (final group in groups.entries)
                                    _LibraryTab(
                                      key: PageStorageKey((anime, group.key)),
                                      rows: group.value,
                                      anime: anime,
                                      style: style,
                                      refresh: refresh,
                                      edit: (item) => change(item),
                                      increment: (item) =>
                                          change(item, quick: true),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _LibraryTab extends StatefulWidget {
  const _LibraryTab({
    super.key,
    required this.rows,
    required this.anime,
    required this.style,
    required this.refresh,
    required this.edit,
    required this.increment,
  });
  final List<Json> rows;
  final bool anime;
  final AppListStyle style;
  final Future<void> Function() refresh;
  final ValueChanged<MediaItem> edit, increment;
  @override
  State<_LibraryTab> createState() => _LibraryTabState();
}

class _LibraryTabState extends State<_LibraryTab> {
  final scroll = ScrollController();
  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  Widget tile(BuildContext context, int index) {
    final row = widget.rows[index];
    final node = object(row['node']);
    final anime = widget.anime;
    final item = _item(node, anime);
    final entry = object(row['list_status']);
    return MediaListCard(
      key: ValueKey(item.id),
      style: widget.style,
      entry: MediaListEntry(
        id: item.id,
        mediaId: item.id,
        title: item.title,
        type: item.type!,
        status: _status(entry, anime),
        coverImage: item.coverImage,
        isAdult: item.isAdult,
        episodes: item.episodes,
        chapters: item.chapters,
        volumes: node['num_volumes'],
        score: (entry['score'] as num? ?? 0).toDouble(),
        progress: _progress(entry, anime),
        progressVolumes: entry['num_volumes_read'] ?? 0,
        repeat: entry[anime ? 'num_times_rewatched' : 'num_times_reread'] ?? 0,
      ),
      onTap: () => _details(context, item),
      onLongPress: () => widget.edit(item),
      onStatusSelect: () => widget.edit(item),
      onIncrement: () => widget.increment(item),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = SettingsManager();
    final cols = widget.anime
        ? settings.resolvedAnimeGridColumnCount
        : settings.resolvedMangaGridColumnCount;
    return Scaffold(
      backgroundColor: context.thadamColors.background,
      floatingActionButton: ListenableBuilder(
        listenable: scroll,
        builder: (context, _) => ListBackToTopButton(
          visible: scroll.hasClients && scroll.offset > 240,
          onPressed: () => AppMotion.backToTop(scroll),
          heroTag: 'mal-list-${identityHashCode(scroll)}',
        ),
      ),
      body: ThadamRefreshIndicator(
        onRefresh: widget.refresh,
        child: CustomScrollView(
          controller: scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            if (widget.rows.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: Text('No matching titles')),
              )
            else if (widget.style.isGrid)
              SliverPadding(
                padding: const EdgeInsets.all(12),
                sliver: SliverGrid.builder(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: cols > 0 ? cols : 3,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 12,
                    childAspectRatio: widget.style == AppListStyle.coverOnlyGrid
                        ? 0.68
                        : 0.52,
                  ),
                  itemCount: widget.rows.length,
                  itemBuilder: tile,
                ),
              )
            else
              SliverList.builder(
                itemCount: widget.rows.length,
                itemBuilder: tile,
              ),
            SliverToBoxAdapter(
              child: SizedBox(height: context.bottomBarPadding),
            ),
          ],
        ),
      ),
    );
  }
}
