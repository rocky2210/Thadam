part of 'shell.dart';

Map<String, String> get _safe => {
  if (!SettingsManager().showAdultContent) 'sfw': 'true',
};

class _Home extends StatefulWidget {
  const _Home();
  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> with _StreamingCards<_Home> {
  bool anime = true;
  int request = 0;
  late Future<List<List<MediaItem>>> future = load();
  Future<List<List<MediaItem>>> load() async {
    final version = ++request;
    final isAnime = anime;
    final kind = _kind(isAnime);
    final groups = await Future.wait([
      for (final filter in [
        isAnime ? 'airing' : 'publishing',
        'bypopularity',
        'upcoming',
        '',
      ])
        catalog
            .get(
              'top/$kind',
              query: {
                ..._safe,
                'limit': '12',
                if (filter.isNotEmpty) 'filter': filter,
              },
            )
            .then((r) => _items(r, isAnime))
            .catchError((_) => <MediaItem>[]),
    ]);
    if (mounted && version == request) {
      trackCards(groups.expand((g) => g), reset: true);
    }
    return groups;
  }

  Future<void> refresh() async {
    catalog.clear();
    setState(() {
      future = load();
    });
    await future;
  }

  Widget icon(bool type) {
    final colors = context.thadamColors;
    final selected = anime == type;
    return IconButton(
      tooltip: type ? 'Anime' : 'Manga',
      visualDensity: VisualDensity.compact,
      style: IconButton.styleFrom(
        backgroundColor: selected
            ? colors.selectedControlFill(colors.accent)
            : Colors.transparent,
        foregroundColor: selected
            ? colors.selectedControlInk(colors.accent)
            : colors.textMuted,
        minimumSize: const Size(34, 34),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      onPressed: () {
        if (!selected) {
          setState(() {
            anime = type;
            future = load();
          });
        }
      },
      icon: Icon(type ? LucideIcons.tv : LucideIcons.book_open, size: 17),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    final labels = [
      anime ? 'TOP AIRING ANIME' : 'TOP PUBLISHING MANGA',
      'MOST POPULAR',
      'UPCOMING',
      'TOP RATED',
    ];
    return Scaffold(
      backgroundColor: colors.background,
      body: ThadamRefreshIndicator(
        onRefresh: refresh,
        child: FutureBuilder<List<List<MediaItem>>>(
          key: ValueKey(anime),
          future: future,
          builder: (context, snapshot) {
            final groups = snapshot.data
                ?.map((g) => g.map(withServices).toList())
                .toList();
            final featured = groups?.where((g) => g.isNotEmpty).firstOrNull;
            return CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                HomeAppBar(
                  actions: colors.minimal
                      ? [
                          Padding(
                            padding: const EdgeInsets.only(right: 12),
                            child: Center(
                              child: _typeToggle(anime, (value) {
                                if (anime == value) return;
                                setState(() {
                                  anime = value;
                                  future = load();
                                });
                              }),
                            ),
                          ),
                        ]
                      : [icon(true), icon(false)],
                ),
                if (groups == null)
                  SliverToBoxAdapter(child: HomeShimmer(colors: colors))
                else if (featured == null)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: _retry(snapshot.error, refresh),
                  )
                else ...[
                  SliverToBoxAdapter(
                    child: FeaturedCarousel(
                      items: featured.take(8).toList(),
                      onTap: (item) => _details(context, item),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: HomeSeasonCards(
                      mediaType: anime ? 'ANIME' : 'MANGA',
                      onSelect: (season, year) => _open(
                        context,
                        _Catalog(
                          initialAnime: anime,
                          initialSeason: season.toLowerCase(),
                          initialYear: year,
                        ),
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: InterestStacksSection(
                      anime: anime,
                      showAdultContent: SettingsManager().showAdultContent,
                      titleBuilder: (stack, entry) => _Details(
                        MediaItem(
                          id: entry.malId,
                          title: entry.title,
                          type: stack.anime ? 'ANIME' : 'MANGA',
                          coverImage: entry.cover ?? '',
                        ),
                      ),
                    ),
                  ),
                  for (final (index, items) in groups.indexed)
                    if (items.isNotEmpty) ...[
                      HomeSectionHeader(labels[index]),
                      HomeMediaRail(
                        items: items,
                        onTap: (item) => _details(context, item),
                      ),
                    ],
                  SliverToBoxAdapter(
                    child: SizedBox(height: context.bottomBarPadding),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Catalog extends StatefulWidget {
  const _Catalog({
    this.initialAnime = true,
    this.initialSeason,
    this.initialYear,
    this.initialGenre,
  });
  final bool initialAnime;
  final String? initialSeason;
  final int? initialYear;
  final Json? initialGenre;
  @override
  State<_Catalog> createState() => _CatalogState();
}

class _CatalogState extends State<_Catalog> {
  final search = TextEditingController();
  Timer? debounce;
  late bool anime = widget.initialAnime;
  bool normalGrid = true;
  bool? minimalGrid;
  bool get grid => SettingsManager().minimalDesign
      ? minimalGrid ?? SettingsManager().resolvedBrowseListStyle.isGrid
      : normalGrid;
  set grid(bool value) {
    if (SettingsManager().minimalDesign) {
      minimalGrid = value;
    } else {
      normalGrid = value;
    }
  }

  final resultCount = ValueNotifier<int?>(null);
  String query = '';
  late _Choices filters = {
    if (widget.initialGenre case final Json genre)
      "genre:${genre['mal_id']}": genre['name'],
    if (widget.initialSeason != null) 'season': widget.initialSeason!,
    if (widget.initialYear != null) 'year': '${widget.initialYear}',
  };
  @override
  void dispose() {
    debounce?.cancel();
    resultCount.dispose();
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    final sort = filters['sort'] ?? '';
    final genres = filters.keys
        .where((k) => k.startsWith('genre:'))
        .map((k) => k.substring(6));
    final params = <String, String>{
      ..._safe,
      if (query.isNotEmpty) 'q': query,
      for (final key in ['status', 'type', 'min_score', 'year', 'season'])
        if (filters[key] != null) key: filters[key]!,
      if (genres.isNotEmpty) 'genres': genres.join(','),
      if (sort.isNotEmpty || query.isEmpty) ...{
        'order_by': switch (sort) {
          '' => 'members',
          'top100' => 'score',
          'oldest' => 'start_date',
          _ => sort,
        },
        'sort': sort == 'title' || sort == 'oldest' ? 'asc' : 'desc',
      },
    };
    return Scaffold(
      backgroundColor: context.thadamColors.background,
      body: NestedScrollView(
        headerSliverBuilder: (context, _) => [
          SliverAppBar(
            pinned: true,
            floating: true,
            toolbarHeight: colors.minimal ? 64 : 76,
            titleSpacing: 16,
            backgroundColor: colors.background,
            surfaceTintColor: Colors.transparent,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Browse',
                  style: AppTypography.sans(
                    color: colors.text,
                    fontSize: AppTypography.pageTitleSize(colors.minimal),
                  ),
                ),
                const SizedBox(height: 3),
                ValueListenableBuilder(
                  valueListenable: resultCount,
                  builder: (context, count, _) => Text(
                    "${anime ? 'Anime' : 'Manga'}${count == null ? '' : ' · $count results'}",
                    style: AppTypography.sans(
                      color: colors.textMuted,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              _filterButton(context, filters, () async {
                final next = await _filters(context, anime, filters);
                if (mounted && next != null) setState(() => filters = next);
              }),
            ],
          ),
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _styleToggle(grid, (v) => setState(() => grid = v)),

                      _typeToggle(
                        anime,
                        (v) => setState(() {
                          anime = v;
                          filters = {};
                        }),
                      ),
                    ],
                  ),
                ),

                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: ValueListenableBuilder<TextEditingValue>(
                    valueListenable: search,
                    builder: (context, value, _) => ThadamSearchField(
                      controller: search,
                      hint: anime ? 'Search anime' : 'Search manga',
                      onChanged: (v) {
                        debounce?.cancel();
                        debounce = Timer(
                          const Duration(milliseconds: 450),
                          () => setState(() => query = v.trim()),
                        );
                      },
                      onClear: value.text.isEmpty
                          ? null
                          : () {
                              debounce?.cancel();
                              search.clear();
                              setState(() => query = '');
                            },
                    ),
                  ),
                ),
                if (filters.keys.any((k) => k != 'sort'))
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Row(
                      spacing: 8,
                      children: [
                        for (final pair in filters.entries)
                          if (pair.key != 'sort')
                            ThadamOutlineChip(
                              icon: LucideIcons.x,
                              label: pair.key == 'min_score'
                                  ? 'Score ≥ ${pair.value}'
                                  : _label(pair.value),
                              selected: true,
                              vibrant: true,
                              onTap: () => setState(() {
                                filters.remove(pair.key);
                                if (pair.key == 'year') {
                                  filters.remove('season');
                                }
                              }),
                            ),
                      ],
                    ),
                  ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    spacing: 8,
                    children: [
                      for (final pair in _sorts.entries)
                        ThadamOutlineChip(
                          icon: pair.value.$2,
                          label: pair.key == '' && query.isNotEmpty
                              ? 'Relevance'
                              : pair.value.$1,
                          selected:
                              sort == pair.key &&
                              !(pair.key.isEmpty &&
                                  filters['status'] ==
                                      (anime ? 'airing' : 'publishing')),
                          category: true,
                          vibrant: true,
                          onTap: () => setState(() {
                            if (pair.key.isEmpty) {
                              if (filters['status'] ==
                                  (anime ? 'airing' : 'publishing')) {
                                filters.remove('status');
                              }
                              filters.remove('sort');
                            } else {
                              filters['sort'] = pair.key;
                            }
                          }),
                        ),
                      ThadamOutlineChip(
                        icon: LucideIcons.radio,
                        label: anime ? 'Airing' : 'Publishing',
                        selected:
                            sort.isEmpty &&
                            filters['status'] ==
                                (anime ? 'airing' : 'publishing'),
                        category: true,
                        vibrant: true,
                        onTap: () => setState(() {
                          final active = anime ? 'airing' : 'publishing';
                          filters.remove('sort');
                          if (sort.isEmpty && filters['status'] == active) {
                            filters.remove('status');
                          } else {
                            filters['status'] = active;
                          }
                        }),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
        body: _Results(
          resultCount: resultCount,
          key: ValueKey((anime, params.toString(), sort)),
          top100: sort == "top100",
          anime: anime,
          grid: grid,
          path: _kind(anime),
          params: params,
        ),
      ),
    );
  }
}

class _Results extends StatefulWidget {
  const _Results({
    required super.key,
    required this.resultCount,
    required this.path,
    required this.top100,
    required this.params,
    required this.anime,
    required this.grid,
  });
  final ValueNotifier<int?> resultCount;
  final String path;
  final Map<String, String> params;
  final bool anime, grid, top100;
  @override
  State<_Results> createState() => _ResultsState();
}

class _ResultsState extends State<_Results> with _StreamingCards<_Results> {
  final items = <int, MediaItem>{};
  bool busy = false, more = true;
  int page = 1;
  Object? error;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && busy) widget.resultCount.value = null;
    });
    load();
  }

  Future<void> load({bool reset = false}) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (reset) catalog.clear();
      final number = reset ? 1 : page;
      final params = {...widget.params};
      final season = params['season'];
      if (season != null) {
        if (widget.anime) {
          params['season_year'] = params.remove('year')!;
        } else {
          params.remove('season');
          params['start_date'] =
              "${params['year']}-${(_seasons.indexOf(season) * 3 + 1).toString().padLeft(2, '0')}-01";
        }
      }
      final response = await catalog.get(
        widget.path,
        query: {...params, 'page': '$number', 'limit': '24'},
      );
      if (!mounted) return;
      if (reset) items.clear();
      for (final row in rows(response['data'])) {
        if (widget.top100 && items.length >= 100) break;
        if (row['mal_id'] is! int) continue;
        final date = DateTime.tryParse(
          row[widget.anime ? 'aired' : 'published']?['from'] ?? '',
        );
        if (season != null && widget.anime) {
          if ((row['season'] ??
                      (date == null
                          ? null
                          : _seasons[(date.month - 1) ~/ 3])) !=
                  season ||
              (row['year'] ?? date?.year).toString() != widget.params['year']) {
            continue;
          }
        } else if (widget.params.containsKey('year')) {
          if (date == null ||
              date.year.toString() != widget.params['year'] ||
              season != null && _seasons[(date.month - 1) ~/ 3] != season) {
            continue;
          }
        }
        final item = _item(row, widget.anime);
        if (!SettingsManager().allowsMedia(item.isAdult)) continue;
        items[item.id] = item;
      }
      trackCards(items.values, reset: reset);
      more =
          response['pagination']?['has_next_page'] == true &&
          (!widget.top100 || items.length < 100);
      widget.resultCount.value = items.length;
      page = number + 1;
    } catch (e) {
      error = e;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!context.thadamColors.minimal) return _results(context, const {});
    return ListenableBuilder(
      listenable: Listenable.merge([
        SettingsManager(),
        malClient.changes,
        malClient,
      ]),
      builder: (context, _) {
        final enabled =
            SettingsManager().minimalDesign &&
            SettingsManager().minimalBrowseStatus &&
            malClient.connected;
        return FutureBuilder<List<Json>>(
          future: enabled ? malClient.library(widget.anime) : null,
          builder: (context, snapshot) {
            final statuses = <int, String>{
              if (enabled && snapshot.connectionState == ConnectionState.done)
                for (final row in snapshot.data ?? const <Json>[])
                  if (row['node']?['id'] is int)
                    row['node']['id']: _status(
                      object(row['list_status']),
                      widget.anime,
                    ),
            };
            return _results(context, statuses);
          },
        );
      },
    );
  }

  Widget _results(BuildContext context, Map<int, String> statuses) {
    final data = items.values.toList();
    final width = MediaQuery.sizeOf(context).width - 32;
    final columns = SettingsManager().resolvedBrowseGridColumnCount;
    final count = columns > 0 ? columns : (width / 115).round().clamp(2, 7);
    Widget card(BuildContext context, int index) {
      final item = withServices(data[index]);
      void open() => _details(context, item);
      return widget.grid
          ? BrowseMediaCard(
              browse: true,
              listStatus: statuses[item.id],
              item: item,
              onTap: open,
            )
          : BrowseListRow(
              browse: true,
              listStatus: statuses[item.id],
              item: item,
              onTap: open,
            );
    }

    final results = ThadamRefreshIndicator(
      onRefresh: () => load(reset: true),
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: widget.grid
                ? SliverGrid.builder(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: count,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      mainAxisExtent:
                          (width - 12 * (count - 1)) /
                              count /
                              BrowseMediaCard.posterRatio +
                          BrowseMediaCard.captionExtent(context),
                    ),
                    itemCount: data.length,
                    itemBuilder: card,
                  )
                : SliverList.builder(itemCount: data.length, itemBuilder: card),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                16,
                16,
                context.bottomBarPadding,
              ),
              child: Center(
                child: busy
                    ? const ThadamSpinner()
                    : error != null
                    ? _retry(error, load)
                    : more
                    ? OutlinedButton(
                        onPressed: load,
                        child: const Text('Load more'),
                      )
                    : data.isEmpty
                    ? const Text('No results')
                    : const SizedBox.shrink(),
              ),
            ),
          ),
        ],
      ),
    );
    return NestedBrowseResults(child: results);
  }
}
