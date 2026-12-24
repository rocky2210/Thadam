part of 'shell.dart';

const _icons = {
  Kind.movies: LucideIcons.film,
  Kind.tv: LucideIcons.tv,
  Kind.anime: LucideIcons.clapperboard,
};

Widget _retry(VoidCallback retry) => Center(
  child: OutlinedButton.icon(
    onPressed: retry,
    icon: const Icon(LucideIcons.refresh_cw),
    label: const Text('Retry Simkl'),
  ),
);
Widget _connect(BuildContext context) => Center(
  child: FilledButton(
    onPressed: () => _open(context, const AccountsSettingsScreen()),
    child: const Text('Connect Simkl'),
  ),
);

class _Segments<T> extends StatelessWidget {
  const _Segments(this.options, this.selected, this.choose);
  final Map<T, (IconData, String)> options;
  final T selected;
  final ValueChanged<T> choose;
  @override
  Widget build(BuildContext context) {
    final c = context.thadamColors;
    return Material(
      color: c.minimal ? Colors.transparent : c.surface,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: c.border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Row(
          children: [
            for (final option in options.entries)
              Expanded(
                child: Semantics(
                  selected: selected == option.key,
                  button: true,
                  child: Material(
                    color: selected == option.key
                        ? c.accent.withValues(alpha: .15)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(9),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(9),
                      onTap: () => choose(option.key),
                      child: Container(
                        height: 40,
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        alignment: Alignment.center,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            spacing: 5,
                            children: [
                              Icon(
                                option.value.$1,
                                size: 16,
                                color: selected == option.key
                                    ? c.accent
                                    : c.textMuted,
                              ),
                              Text(
                                option.value.$2,
                                style: AppTypography.sans(
                                  fontSize: 13,
                                  color: selected == option.key
                                      ? c.accent
                                      : c.textMuted,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

Widget _kindSelector(Kind kind, ValueChanged<Kind> choose) => Padding(
  padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
  child: _Segments(
    {for (final k in Kind.values) k: (_icons[k]!, k.label)},
    kind,
    choose,
  ),
);

Widget _genreBrowse(Kind kind, String genre) {
  return StatefulBuilder(
    builder: (context, setRouteState) => ListenableBuilder(
      listenable: simkl,
      builder: (context, _) => _Catalog(
        key: ValueKey(kind),
        kind: kind,
        tab: AppStartPage.browse,
        initialGenre: genre,
        choose: (next) => setRouteState(() => kind = next),
      ),
    ),
  );
}

class _Catalog extends StatefulWidget {
  const _Catalog({
    super.key,
    required this.kind,
    required this.tab,
    this.failed = false,
    this.refresh,
    required this.choose,
    this.browse,
    this.initialGenre = 'Any',
  });
  final Kind kind;
  final AppStartPage tab;
  final ValueChanged<Kind> choose;
  final VoidCallback? browse;
  final Future<void> Function()? refresh;
  final String initialGenre;
  final bool failed;
  @override
  State<_Catalog> createState() => _CatalogState();
}

class _CatalogState extends State<_Catalog>
    with SingleTickerProviderStateMixin {
  bool get library => widget.tab == AppStartPage.list;
  bool get home => widget.tab == AppStartPage.home;
  bool searchOpen = false;
  final focus = FocusNode();
  late _Filters filters = _Filters()..genre = widget.initialGenre;
  List<TitleData> catalog = [];
  final search = TextEditingController();
  late final statuses = ['all', ...widget.kind.statuses];
  late final tabs = ThadamTabController(
    vsync: this,
    length: statuses.length,
    initialIndex: statuses
        .indexWhere(
          (s) => statusKeys[s] == SettingsManager().simklTab(widget.kind.name),
        )
        .clamp(0, statuses.length - 1),
  );
  final _gridOverrides = <bool, bool>{};
  bool? get overrideGrid => _gridOverrides[SettingsManager().minimalDesign];
  set overrideGrid(bool value) =>
      _gridOverrides[SettingsManager().minimalDesign] = value;
  AppListStyle get style {
    final settings = SettingsManager();
    final preferred = library
        ? settings.resolvedAnimeListStyle
        : settings.resolvedBrowseListStyle;
    final grid =
        overrideGrid ??
        (library || settings.minimalDesign ? preferred.isGrid : true);
    if (grid == preferred.isGrid) return preferred;
    return grid ? AppListStyle.compactGrid : AppListStyle.compact;
  }

  bool get grid => style.isGrid;
  String query = '';

  Timer? debounce;
  late Future<List<TitleData>> data = fetch();
  Future<List<TitleData>> fetch() =>
      simkl.catalog(widget.kind, home ? 'today' : 'week', query);
  void clearSearch() {
    debounce?.cancel();
    search.clear();
    setState(() {
      query = '';
      if (!library) data = fetch();
    });
  }

  void reload() => setState(() {
    data = fetch();
  });
  @override
  void dispose() {
    focus.dispose();
    search.dispose();
    debounce?.cancel();
    if (library) tabs.dispose();
    super.dispose();
  }

  bool checkingAnimation = false;
  int unknownAnimation = 0;
  int filterRevision = 0;

  Future<void> applyFilters(_Filters next) async {
    final revision = ++filterRevision;
    final session = simkl.generation;
    bool current() =>
        mounted && revision == filterRevision && session == simkl.generation;
    final missing = [
      if (library && widget.kind != Kind.anime && next.animation != 'Any')
        for (final entry in simkl.entries(widget.kind))
          if (allowed(entry.title) && simkl.isAnimated(entry.title) == null)
            entry.title,
    ];
    setState(() {
      filters = next;
      checkingAnimation = missing.isNotEmpty;
      unknownAnimation = 0;
    });
    if (missing.isEmpty) return;
    // Resolve only missing genre data, one request at a time so changing
    // filters or leaving the list can stop work without a queued backlog.
    var failures = 0;
    for (final title in missing) {
      if (!current()) return;
      try {
        await simkl.details(title);
        failures = 0;
      } catch (_) {
        if (++failures >= 3) break;
      }
      if (!current()) return;
      if (simkl.isAnimated(title) == (next.animation == 'Animation only')) {
        setState(() {});
      }
    }
    if (!current()) return;
    setState(() {
      checkingAnimation = false;
      unknownAnimation = missing
          .where((t) => simkl.isAnimated(t) == null)
          .length;
    });
  }

  void open(TitleData item) => _open(context, _Details(item));
  bool allowed(TitleData t) => SettingsManager().allowsMedia(t.media.isAdult);
  Widget get selector => _kindSelector(widget.kind, widget.choose);
  @override
  Widget build(BuildContext context) {
    final c = context.thadamColors;
    if (home) {
      return Scaffold(
        backgroundColor: c.background,
        body: FutureBuilder<List<TitleData>>(
          future: data,
          builder: (context, s) {
            final titles = s.data?.where(allowed).toList() ?? [];
            void tap(MediaItem item) =>
                open(titles.firstWhere((t) => t.id == item.id));
            return CustomScrollView(
              slivers: [
                HomeAppBar(
                  actions: [
                    IconButton(
                      tooltip: 'Browse',
                      onPressed: widget.browse,
                      icon: const Icon(LucideIcons.search, size: 20),
                    ),
                  ],
                ),
                SliverToBoxAdapter(child: selector),
                if (titles.isNotEmpty)
                  SliverToBoxAdapter(
                    child: FeaturedCarousel(
                      items: titles.take(6).map((t) => t.media).toList(),
                      onTap: tap,
                    ),
                  ),
                if (titles.isNotEmpty) ...[
                  HomeSectionHeader('Trending on Simkl', onTap: widget.browse),
                  HomeMediaRail(
                    items: titles.take(20).map((t) => t.media).toList(),
                    onTap: tap,
                  ),
                  if (titles.any((e) => e.score != null)) ...[
                    const HomeSectionHeader('Top rated today'),
                    HomeMediaRail(
                      items:
                          (titles
                                  .where((e) => e.score != null)
                                  .map((t) => t.media)
                                  .toList()
                                ..sort(
                                  (a, b) => (b.averageScore ?? 0).compareTo(
                                    a.averageScore ?? 0,
                                  ),
                                ))
                              .take(20)
                              .toList(),
                      onTap: tap,
                    ),
                  ],
                  if (titles.any(
                    (t) => t.year == DateTime.now().year.toString(),
                  )) ...[
                    const HomeSectionHeader('New this year'),
                    HomeMediaRail(
                      items: titles
                          .where(
                            (t) => t.year == DateTime.now().year.toString(),
                          )
                          .take(20)
                          .map((t) => t.media)
                          .toList(),
                      onTap: tap,
                    ),
                  ],
                ] else
                  SliverToBoxAdapter(
                    child: s.hasError
                        ? _retry(reload)
                        : s.hasData
                        ? const Center(child: Text('No titles'))
                        : const Center(child: ThadamSpinner()),
                  ),
                SliverToBoxAdapter(
                  child: SizedBox(height: context.bottomBarPadding),
                ),
              ],
            );
          },
        ),
      );
    }
    final entries = simkl
        .entries(widget.kind)
        .where(
          (e) =>
              allowed(e.title) &&
              e.title.title.toLowerCase().contains(query.toLowerCase()),
        )
        .toList();
    final sorted = filters.apply(entries.map((e) => e.title), true);
    List<TitleData> filtered(String status) => [
      for (final t in sorted)
        if (status == 'all' || simkl.entry(t)?.status == status) t,
    ];
    final toggle = ThadamIconToggle(
      first: (LucideIcons.layout_grid, 'Grid view'),
      second: (LucideIcons.list, 'List view'),
      firstSelected: grid,
      onChanged: (v) => setState(() => overrideGrid = v),
    );
    return Scaffold(
      backgroundColor: c.background,
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        backgroundColor: c.background,
        surfaceTintColor: Colors.transparent,
        title: library
            ? const AccountPageTitle('My List')
            : Text(
                'Browse',
                style: AppTypography.sans(
                  color: c.text,
                  fontSize: AppTypography.pageTitleSize(c.minimal),
                ),
              ),
        actions: [
          if (library)
            IconButton(
              tooltip: searchOpen ? 'Close search' : 'Search',
              icon: Icon(searchOpen ? LucideIcons.x : LucideIcons.search),
              onPressed: () {
                clearSearch();
                setState(() => searchOpen = !searchOpen);
                if (searchOpen) {
                  focus.requestFocus();
                } else {
                  focus.unfocus();
                }
              },
            )
          else
            toggle,
          IconButton(
            tooltip: 'Filter and sort',
            icon: Badge(
              isLabelVisible: filters.active,
              child: const Icon(LucideIcons.sliders_horizontal),
            ),
            onPressed: () async {
              final result = await _filterSheet(
                context,
                filters,
                library ? entries.map((e) => e.title).toList() : catalog,
                library,
                widget.kind,
              );
              if (mounted && result != null) await applyFilters(result);
            },
          ),
        ],
      ),
      body: Column(
        children: [
          if (library)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  toggle,
                  Material(
                    color: c.minimal ? Colors.transparent : c.surface,
                    shape: RoundedRectangleBorder(
                      side: BorderSide(color: c.border),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        for (final k in Kind.values)
                          IconButton(
                            tooltip: k.label,
                            isSelected: k == widget.kind,
                            style: IconButton.styleFrom(
                              fixedSize: const Size(42, 42),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              backgroundColor: k == widget.kind
                                  ? c.accent.withValues(alpha: .15)
                                  : Colors.transparent,
                              foregroundColor: k == widget.kind
                                  ? c.accent
                                  : c.textMuted,
                            ),
                            icon: Icon(_icons[k], size: 19),
                            onPressed: () => widget.choose(k),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            )
          else
            selector,
          if (!library || searchOpen)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: ValueListenableBuilder(
                valueListenable: search,
                builder: (context, value, _) => ThadamSearchField(
                  controller: search,
                  focusNode: focus,
                  hint: library
                      ? 'Search my list'
                      : 'Search ${widget.kind.label.toLowerCase()}',
                  onClear: value.text.isEmpty ? null : clearSearch,
                  onChanged: (value) {
                    debounce?.cancel();
                    debounce = Timer(
                      Duration(milliseconds: library ? 0 : 450),
                      () {
                        if (mounted) {
                          setState(() {
                            query = value.trim();
                            if (!library) data = fetch();
                          });
                        }
                      },
                    );
                  },
                ),
              ),
            ),
          if (!library && filters.genre != 'Any')
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: ThadamOutlineChip(
                  label: filters.genre,
                  icon: LucideIcons.x,
                  onTap: () => setState(() => filters.genre = 'Any'),
                ),
              ),
            ),
          if (checkingAnimation)
            const LinearProgressIndicator(
              semanticsLabel: 'Checking animation genres',
            ),
          if (unknownAnimation > 0)
            TextButton(
              onPressed: () => applyFilters(filters),
              child: Text('Missing genre data for $unknownAnimation · Retry'),
            ),
          if (library && simkl.connected) ...[
            if (widget.failed && widget.refresh != null)
              _retry(widget.refresh!),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 0, 6),
              child: ThadamListTabBar(
                controller: tabs,
                statuses: [for (final s in statuses) statusKeys[s]!],
                statusLabels: {
                  for (final s in statuses) statusKeys[s]!: statusLabels[s]!,
                },
                counts: {
                  for (final status in statuses)
                    statusKeys[status]!: filtered(status).length,
                },
              ),
            ),
          ],
          Expanded(
            child: library
                ? !simkl.connected
                      ? _connect(context)
                      : !simkl.loaded
                      ? widget.failed
                            ? const SizedBox()
                            : const Center(child: ThadamSpinner())
                      : TabBarView(
                          controller: tabs,
                          children: [
                            for (final status in statuses)
                              _Results(
                                key: ValueKey((status, query, style)),
                                items: filtered(status),
                                style: style,
                                library: true,
                                refresh: widget.refresh,
                                open: open,
                              ),
                          ],
                        )
                : FutureBuilder<List<TitleData>>(
                    future: data,
                    builder: (context, s) {
                      if (s.hasError) return _retry(reload);
                      if (s.connectionState != ConnectionState.done) {
                        return const Center(child: ThadamSpinner());
                      }
                      catalog = s.requireData.where(allowed).toList();
                      final items = filters.apply(catalog, false);
                      return _Results(
                        key: ValueKey((query, style)),
                        items: items,
                        style: style,
                        open: open,
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _Results extends StatefulWidget {
  const _Results({
    super.key,
    required this.items,
    required this.style,
    required this.open,
    this.library = false,

    this.refresh,
  });
  final List<TitleData> items;
  final bool library;
  final AppListStyle style;
  bool get grid => style.isGrid;
  final ValueChanged<TitleData> open;
  final Future<void> Function()? refresh;
  @override
  State<_Results> createState() => _ResultsState();
}

class _ResultsState extends State<_Results> {
  final scroll = ScrollController();
  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  final updating = <int>{};
  Future<void> increment(Entry entry) async {
    final t = entry.title;
    if (!updating.add(t.id)) return;
    try {
      final episodes = await simkl.episodes(t);
      if (!mounted || simkl.entry(t) != entry) return;
      // Simkl episode rows are sorted by season and episode. Skip specials,
      // already watched episodes and releases that have not aired yet.
      final next = entry.nextEpisode(episodes);
      if (next == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No new episodes available')),
        );
        return;
      }
      await simkl.save(
        t,
        entry,
        status: 'watching',
        rating: entry.rating,
        watched: {...entry.watched, next.key},
        watchDate: (_) => DateTime.now(),
        quickProgress: true,
        changeMovieDate: false,
      );
      if (mounted) SoundPlayer.listProgress();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not confirm progress. Refresh My List.'),
          ),
        );
      }
    } finally {
      updating.remove(t.id);
    }
  }

  Widget tile(BuildContext context, int index) {
    final t = widget.items[index];
    final m = t.media;
    final entry = simkl.entry(t);
    final status = statusKeys[entry?.status];
    void open() => widget.open(t);
    void edit() => _edit(context, t);
    if (widget.library && entry != null) {
      return MediaListCard(
        key: ValueKey(t.id),
        style: widget.style,
        movie: t.kind == Kind.movies,
        progressLabel: entry.seasonProgress,
        entry: MediaListEntry(
          id: t.id,
          mediaId: t.id,
          status: status ?? 'CURRENT',
          type: 'ANIME',
          title: t.title,
          coverImage: m.coverImage,
          isAdult: m.isAdult,
          episodes: t.kind == Kind.movies ? 1 : m.episodes,
          score: entry.rating.toDouble(),
          progress: t.kind == Kind.movies
              ? (entry.status == 'completed' ? 1 : 0)
              : entry.count,
          progressVolumes: 0,
          repeat: 0,
          releaseYear: integer(t.year),
        ),
        onTap: open,
        onLongPress: edit,
        onStatusSelect: edit,
        onIncrement: () => increment(entry),
      );
    }
    return widget.grid
        ? BrowseMediaCard(
            item: m,
            browse: true,
            onTap: open,
            listStatus: status,
          )
        : BrowseListRow(item: m, browse: true, onTap: open, listStatus: status);
  }

  @override
  Widget build(BuildContext context) {
    final settings = SettingsManager();
    final columns = widget.library
        ? settings.resolvedAnimeGridColumnCount
        : settings.resolvedBrowseGridColumnCount;
    final count = columns > 0
        ? columns
        : ((MediaQuery.sizeOf(context).width - 32) / 115).round().clamp(2, 7);
    final padding = widget.library
        ? EdgeInsets.fromLTRB(
            widget.grid ? 12 : 0,
            10,
            widget.grid ? 12 : 0,
            context.bottomBarPadding + 16,
          )
        : EdgeInsets.fromLTRB(16, 12, 16, context.bottomBarPadding + 16);
    const physics = AlwaysScrollableScrollPhysics();
    Widget content = widget.items.isEmpty
        ? ListView(
            controller: scroll,
            physics: physics,
            children: [
              Padding(
                padding: const EdgeInsets.all(40),
                child: Center(child: Text('No titles found')),
              ),
            ],
          )
        : widget.grid
        ? LayoutBuilder(
            builder: (context, size) => GridView.builder(
              controller: scroll,
              physics: physics,
              padding: padding,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: count,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: widget.style == AppListStyle.coverOnlyGrid
                    ? 0.68
                    : 0.52,
                mainAxisExtent: widget.library
                    ? null
                    : (size.maxWidth - 32 - 12 * (count - 1)) /
                              count /
                              BrowseMediaCard.posterRatio +
                          BrowseMediaCard.captionExtent(context),
              ),
              itemCount: widget.items.length,
              itemBuilder: tile,
            ),
          )
        : ListView.builder(
            controller: scroll,
            physics: physics,
            padding: padding,
            itemCount: widget.items.length,
            itemBuilder: tile,
          );
    return Scaffold(
      backgroundColor: context.thadamColors.background,
      body: widget.refresh == null
          ? content
          : ThadamRefreshIndicator(onRefresh: widget.refresh!, child: content),
      floatingActionButton: ListenableBuilder(
        listenable: scroll,
        builder: (context, _) => ListBackToTopButton(
          visible: scroll.positions.length == 1 && scroll.position.pixels > 240,
          onPressed: () => AppMotion.backToTop(scroll),
          heroTag: 'simkl-${identityHashCode(scroll)}',
        ),
      ),
    );
  }
}
