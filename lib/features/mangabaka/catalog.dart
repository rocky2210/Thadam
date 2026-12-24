part of 'shell.dart';

const _formats = {
  'manga': 'Manga',
  'manhwa': 'Manhwa',
  'manhua': 'Manhua',
  'oel': 'OEL',
  'novel': 'Novel',
  'other': 'Other',
};
const _stateIcons = {
  'reading': LucideIcons.play,
  'plan_to_read': LucideIcons.clock,
  'considering': LucideIcons.bookmark,
  'completed': LucideIcons.circle_check,
  'paused': LucideIcons.pause,
  'dropped': LucideIcons.x,
  'rereading': LucideIcons.repeat_2,
};
const _states = mangaBakaStates;
const _tabs = mangaBakaTabs;
const _publication = {
  'releasing': 'Releasing',
  'completed': 'Completed',
  'hiatus': 'Hiatus',
  'upcoming': 'Upcoming',
  'cancelled': 'Cancelled',
  'unknown': 'Unknown',
};
const _sorts = {
  'popularity_desc': 'Popular',
  'trending_7d': 'Trending',
  'latest': 'Latest',
  'score_desc': 'Top Rated',
  'top100': 'Top 100',
  'published_start_date_desc': 'Newest',
};
const _librarySorts = {
  'updated_at_desc': 'Recently updated',
  'created_at_desc': 'Recently added',
  'title_asc': 'Title',
  'my_rating_desc': 'My rating',
  'priority_desc': 'Priority',
};
bool _adult(Json item) =>
    const ['erotica', 'pornographic'].contains(item['content_rating']);
bool _allowed(Json item) => SettingsManager().allowsMedia(_adult(item));
Json get _ratings => {
  'content_rating': [
    'safe',
    'suggestive',
    if (SettingsManager().showAdultContent) ...['erotica', 'pornographic'],
  ],
};

String _title(Json series) {
  final titles = rows(series['titles']);
  final lang = series['original_language'];
  final preferred = switch (SettingsManager().defaultTitleLanguage) {
    TitleLanguage.english => 'en',
    TitleLanguage.romaji => '$lang-Latn',
    TitleLanguage.native => lang,
  };
  for (final code in [preferred, 'en', lang]) {
    final matches = titles.where((t) => t['language'] == code);
    final match =
        matches.where((t) => t['is_primary'] == true).firstOrNull ??
        matches.firstOrNull;
    if (match != null) return match['title'];
  }
  return titles.firstOrNull?['title'] ?? 'Untitled';
}

String _cover(Json series) {
  final cover = object(series['cover']);
  return (cover['url_template'] as String?)
          ?.replaceAll('{width}', '480')
          .replaceAll('{format}', 'jpg') ??
      cover['x350'] ??
      '';
}

Widget _poster(Json item, {double width = 68}) => ClipRRect(
  borderRadius: BorderRadius.circular(10),
  child: ThadamMediaImage(
    imageUrl: _cover(item),
    isAdult: _adult(item),
    fit: BoxFit.cover,
    width: width,
    height: width * 1.5,
    errorWidget: (_, _, _) => const Icon(LucideIcons.book_open),
  ),
);

MediaItem _item(Json series) => MediaItem(
  id: series['id'],
  title: _title(series),
  type: 'MANGA',
  format: _formats[series['type']],
  status: _publication[series['status']],
  coverImage: _cover(series),
  isAdult: _adult(series),
  averageScore: (series['rating'] as num?)?.toDouble(),
);

Widget _card(
  BuildContext context,
  Json row, {
  bool grid = true,
  bool browse = false,
  String? listStatus,
}) {
  final series = object(row['series'] ?? row);
  final item = _item(series);
  void open() => _open(context, _Details(series));
  if (grid)
    return BrowseMediaCard(
      browse: browse,
      listStatus: listStatus,
      item: item,
      onTap: open,
    );
  final tile = BrowseListRow(
    browse: browse,
    listStatus: listStatus,
    item: item,
    onTap: open,
  );
  if (row['note'] == null) return tile;
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      tile,
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(row['note']),
      ),
    ],
  );
}

// Only presentation styles use the shared card's status names. API writes
// always use MangaBaka's original state and unrounded progress.
const _cardStates = {
  'reading': 'CURRENT',
  'plan_to_read': 'PLANNING',
  'considering': 'PLANNING',
  'paused': 'PAUSED',
  'dropped': 'DROPPED',
  'completed': 'COMPLETED',
  'rereading': 'REPEATING',
};

class _Catalog extends StatefulWidget {
  final _LibraryStore? store, browseStore;
  final String? initialType;
  final Json? initialGenre;
  final List<Json>? lists;
  final Future<void> Function()? reloadLists;
  bool get library => store != null;
  const _Catalog({
    this.store,
    this.browseStore,
    this.initialType,
    this.initialGenre,
    this.lists,
    this.reloadLists,
  });
  @override
  State<_Catalog> createState() => _CatalogState();
}

class _CatalogState extends State<_Catalog>
    with SingleTickerProviderStateMixin {
  late final TabController tabs;
  int get defaultTabIndex => _tabs.keys
      .toList()
      .indexOf(SettingsManager().mangaBakaDefaultTab)
      .clamp(0, _tabs.length - 1);
  late int lastDefaultTab = defaultTabIndex;
  final search = TextEditingController();
  final focus = FocusNode();
  Timer? timer;
  String query = '';
  late String? type = widget.initialType;
  String? publication, sort;
  late Json? genre = widget.initialGenre;
  @override
  void initState() {
    super.initState();
    tabs = ThadamTabController(
      length: _tabs.length,
      vsync: this,
      initialIndex: lastDefaultTab,
    );
    widget.store?.ensureLoaded();
    widget.store?.addListener(settingsChanged);
    SettingsManager().addListener(settingsChanged);
  }

  late AppListStyle preferred = preferredStyle;
  AppListStyle get preferredStyle => widget.library
      ? SettingsManager().resolvedMangaListStyle
      : SettingsManager().resolvedBrowseListStyle;
  void settingsChanged() {
    if (!mounted) return;
    if (widget.library && lastDefaultTab != defaultTabIndex) {
      lastDefaultTab = defaultTabIndex;
      tabs.index = lastDefaultTab;
    }
    setState(() {
      if (preferred != preferredStyle) {
        gridOverride = null;
        minimalGridOverride = null;
        preferred = preferredStyle;
      }
    });
  }

  int? listId;
  bool searchOpen = false;
  bool privateOnly = false;
  @override
  void didUpdateWidget(_Catalog oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.lists != null &&
        !widget.lists!.any((list) => list['id'] == listId)) {
      listId = null;
    }
  }

  Future<void> refreshLibrary() async {
    await Future.wait([
      widget.store!.refresh(),
      if (widget.reloadLists != null) widget.reloadLists!(),
    ]);
  }

  bool? gridOverride, minimalGridOverride;
  bool get grid => SettingsManager().minimalDesign
      ? minimalGridOverride ?? preferred.isGrid
      : gridOverride ?? (!widget.library || preferred.isGrid);
  void toggleSearch() {
    setState(() => searchOpen = !searchOpen);
    if (searchOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && searchOpen) focus.requestFocus();
      });
    } else {
      focus.unfocus();
      timer?.cancel();
      search.clear();
      query = '';
    }
  }

  @override
  void dispose() {
    widget.store?.removeListener(settingsChanged);
    SettingsManager().removeListener(settingsChanged);
    timer?.cancel();
    search.dispose();
    focus.dispose();
    tabs.dispose();
    super.dispose();
  }

  void changed(String value) {
    timer?.cancel();
    timer = Timer(const Duration(milliseconds: 420), () {
      if (mounted) setState(() => query = value.trim());
    });
  }

  void filters() {
    focus.unfocus();
    String? format = type, status = publication, order = sort;
    bool onlyPrivate = privateOnly;
    Json? selectedGenre = genre;
    showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: context.thadamAnimationStyle,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, update) {
          Widget choices(
            String label,
            Map<String, String> values,
            String? current,
            ValueChanged<String?> change,
          ) => filterSection(context, label, [
            for (final option in values.entries)
              ThadamOutlineChip(
                label: option.value,
                vibrant: true,
                selected: current == option.key,
                onTap: () => update(
                  () => change(current == option.key ? null : option.key),
                ),
              ),
          ]);
          return CatalogFilters(
            sections: [
              if (widget.library)
                filterSection(context, 'Visibility', [
                  ThadamOutlineChip(
                    label: 'Private only',
                    icon: LucideIcons.lock,
                    vibrant: true,
                    selected: onlyPrivate,
                    onTap: () => update(() => onlyPrivate = !onlyPrivate),
                  ),
                ]),
              if (genre != null)
                filterSection(context, 'Genre', [
                  ThadamOutlineChip(
                    label: genre!['name'],
                    selected: selectedGenre != null,
                    onTap: () => update(() {
                      selectedGenre = selectedGenre == null ? genre : null;
                    }),
                  ),
                ]),
              choices('Format', _formats, format, (v) => format = v),
              choices('Publication', _publication, status, (v) => status = v),
              choices(
                'Sort by',
                widget.library ? _librarySorts : _sorts,
                order,
                (v) => order = v,
              ),
            ],
            onReset: () => update(() {
              format = status = order = null;
              onlyPrivate = false;
              selectedGenre = null;
            }),
            onApply: () {
              setState(() {
                type = format;
                publication = status;
                genre = selectedGenre;
                sort = order;
                privateOnly = onlyPrivate;
              });
              Navigator.pop(ctx);
            },
          );
        },
      ),
    );
  }

  String get browseSort =>
      sort ?? (query.isEmpty ? 'popularity_desc' : 'relevance_desc');

  Widget quickSort() {
    const options = {
      'trending_7d': LucideIcons.flame,
      'popularity_desc': LucideIcons.trending_up,
      'score_desc': LucideIcons.star,
      'top100': LucideIcons.trophy,
      'latest': LucideIcons.clock,
      'published_start_date_desc': LucideIcons.arrow_down,
    };
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
      child: Row(
        spacing: 8,
        children: [
          for (final option in options.entries)
            ThadamOutlineChip(
              category: true,
              label: _sorts[option.key]!,
              icon: option.value,
              vibrant: true,
              selected: browseSort == option.key,
              onTap: () {
                focus.unfocus();
                timer?.cancel();
                setState(() {
                  query = search.text.trim();
                  sort = sort == option.key ? null : option.key;
                });
              },
            ),
        ],
      ),
    );
  }

  Widget browseResults() {
    final store = widget.browseStore;
    if (store == null ||
        !SettingsManager().minimalDesign ||
        !SettingsManager().minimalBrowseStatus) {
      return _browsePages(const {});
    }
    store.ensureLoaded();
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) => _browsePages({
        for (final row in store.entries)
          row['series']['id']: _cardStates[row['entry']['state']] ?? 'CURRENT',
      }),
    );
  }

  Widget _browsePages(Map<int, String> statuses) => _Pages(
    statuses: statuses,
    top100: sort == 'top100',
    key: ValueKey((query, type, publication, sort, genre?['id'])),
    path: '/v2/series/search',
    grid: grid,
    query: {
      if (query.isNotEmpty) 'q': query,
      if (type != null) 'type': type,
      if (genre != null) 'tag': genre!['id'].toString(),
      if (publication != null) 'status': publication,
      'sort_by': browseSort == 'top100' ? 'score_desc' : browseSort,
      ..._ratings,
    },
  );

  @override
  Widget build(BuildContext context) {
    final library = widget.library;
    final store = widget.store;
    final custom = widget.lists != null;
    final groups = store?.groups(
      custom: custom,
      privateOnly: privateOnly,
      listId: listId,
      search: query,
      format: type,
      publication: publication,
      sort: sort,
    );
    final counts = store?.ready == true
        ? groups!.map((key, value) => MapEntry(key, value.length))
        : null;
    return Scaffold(
      backgroundColor: context.thadamColors.background,
      appBar: AppBar(
        backgroundColor: context.thadamColors.background,
        toolbarHeight: custom
            ? 56
            : context.thadamColors.minimal
            ? 64
            : 76,
        titleSpacing: 16,
        actionsIconTheme: IconThemeData(
          color: context.thadamColors.textMuted,
          size: 19,
        ),
        title: custom
            ? Text(
                'My Lists',
                style: AppTypography.display(
                  color: context.thadamColors.text,
                  fontSize: AppTypography.pageTitleSize(
                    context.thadamColors.minimal,
                  ),
                ),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  library
                      ? const AccountPageTitle('My Library')
                      : Text(
                          'Browse',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.sans(
                            color: context.thadamColors.text,
                            fontSize: AppTypography.pageTitleSize(
                              context.thadamColors.minimal,
                            ),
                          ),
                        ),
                  const SizedBox(height: 3),
                  Text(
                    !library
                        ? 'MangaBaka'
                        : counts != null
                        ? "${counts['ALL']} titles"
                        : mangaBaka.connected
                        ? 'Loading…'
                        : 'Not connected',
                    style: AppTypography.sans(
                      color: context.thadamColors.textMuted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
        actions: [
          if (library && mangaBaka.connected)
            IconButton(
              onPressed: toggleSearch,
              tooltip: searchOpen ? 'Close search' : 'Search',
              icon: Icon(searchOpen ? LucideIcons.x : LucideIcons.search),
            ),
          if (custom) ...[
            IconButton(
              tooltip: 'Refresh lists',
              onPressed: refreshLibrary,
              icon: const Icon(LucideIcons.refresh_cw),
            ),
          ],
          if (library && widget.lists == null && mangaBaka.connected) ...[
            IconButton(
              tooltip: 'My Lists',
              onPressed: () => _open(context, _Lists(store!)),
              icon: const Icon(LucideIcons.list),
            ),
            IconButton(
              tooltip: 'My Stacks',
              onPressed: () => _open(context, const _Stacks()),
              icon: const Icon(LucideIcons.layers),
            ),
          ],
          if (!library || mangaBaka.connected)
            IconButton(
              tooltip: 'Filter and sort',
              onPressed: filters,
              icon: Icon(
                LucideIcons.sliders_horizontal,
                color:
                    privateOnly ||
                        type != null ||
                        publication != null ||
                        genre != null ||
                        sort != null
                    ? context.thadamColors.accent
                    : null,
              ),
            ),
        ],
      ),
      body: library && !mangaBaka.connected
          ? _connect(context)
          : Column(
              crossAxisAlignment: custom
                  ? CrossAxisAlignment.start
                  : CrossAxisAlignment.center,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                  child: Row(
                    children: [
                      ThadamIconToggle(
                        first: (LucideIcons.layout_grid, 'Grid view'),
                        second: (LucideIcons.list, 'List view'),
                        firstSelected: grid,
                        onChanged: (v) => setState(() {
                          if (SettingsManager().minimalDesign) {
                            minimalGridOverride = v;
                          } else {
                            gridOverride = v;
                          }
                        }),
                      ),
                      if (genre != null) ...[
                        const SizedBox(width: 10),
                        Flexible(
                          child: InputChip(
                            label: Text(
                              genre!['name'],
                              overflow: TextOverflow.ellipsis,
                            ),
                            onDeleted: () => setState(() => genre = null),
                          ),
                        ),
                      ],
                      if (privateOnly) ...[
                        const SizedBox(width: 10),
                        Flexible(
                          child: InputChip(
                            label: const Text('Private only'),
                            avatar: const Icon(LucideIcons.lock, size: 14),
                            onDeleted: () =>
                                setState(() => privateOnly = false),
                          ),
                        ),
                      ],
                      if (custom && privateOnly)
                        IconButton(
                          tooltip: 'New list',
                          onPressed: () =>
                              _createList(context, widget.reloadLists!),
                          icon: const Icon(LucideIcons.plus),
                        )
                      else if (custom) ...[
                        const Spacer(),
                        TextButton.icon(
                          onPressed: () =>
                              _createList(context, widget.reloadLists!),
                          icon: const Icon(LucideIcons.plus, size: 18),
                          label: const Text('New list'),
                        ),
                      ],
                    ],
                  ),
                ),
                if (!library || searchOpen)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                    child: ValueListenableBuilder(
                      valueListenable: search,
                      builder: (context, value, _) => ThadamSearchField(
                        hint: custom
                            ? 'Search your lists'
                            : library
                            ? 'Search library'
                            : 'Search MangaBaka',
                        controller: search,
                        focusNode: focus,
                        onChanged: changed,
                        onClear: value.text.isEmpty
                            ? null
                            : () {
                                timer?.cancel();
                                search.clear();
                                setState(() => query = '');
                              },
                      ),
                    ),
                  ),
                if (!library) quickSort(),
                if (custom)
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Row(
                      spacing: 8,
                      children: [
                        ThadamOutlineChip(
                          label: 'All lists',
                          icon: LucideIcons.list,
                          selected: listId == null,
                          compact: true,
                          onTap: () => setState(() => listId = null),
                        ),
                        for (final list in widget.lists!)
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: MediaQuery.sizeOf(context).width * .78,
                            ),
                            child: ThadamOutlineChip(
                              label: list['name'],
                              icon: list['is_private'] == true
                                  ? LucideIcons.lock
                                  : null,
                              compact: true,
                              selected: listId == list['id'],
                              onTap: () => setState(() => listId = list['id']),
                            ),
                          ),
                      ],
                    ),
                  ),
                if (library)
                  Padding(
                    padding: const EdgeInsets.only(left: 16),
                    child: ThadamListTabBar(
                      controller: tabs,
                      statuses: _tabs.keys.toList(),
                      statusLabels: _tabs,
                      counts: counts,
                      icons: _stateIcons,
                      tints: {
                        'reading': context.thadamColors.success,
                        'plan_to_read': context.thadamColors.info,
                        'considering': context.thadamColors.accent,
                        'completed': context.thadamColors.text,
                        'paused': context.thadamColors.warning,
                        'dropped': context.thadamColors.error,
                        'rereading': context.thadamColors.success,
                      },
                    ),
                  ),
                if (store != null && !store.ready && store.error == null)
                  if (context.thadamColors.minimal)
                    const Center(child: Text('Loading library…'))
                  else
                    const LinearProgressIndicator(),
                if (store?.error != null) _retry(store!.error, refreshLibrary),
                Expanded(
                  child: library
                      ? TabBarView(
                          controller: tabs,
                          children: [
                            for (final state in _tabs.keys)
                              _Pages(
                                key: ValueKey((
                                  state,
                                  listId,
                                  privateOnly,
                                  query,
                                  type,
                                  publication,
                                  sort,
                                )),
                                grid: grid,
                                libraryRows: groups![state],
                                refresh: refreshLibrary,
                                emptyLabel: !store!.ready
                                    ? ''
                                    : custom && widget.lists!.isEmpty
                                    ? 'Create a list to organize your library.'
                                    : 'No titles match this status.',
                              ),
                          ],
                        )
                      : browseResults(),
                ),
              ],
            ),
    );
  }
}

class _Pages extends StatefulWidget {
  final String path;
  final Json query;
  final bool grid;
  final bool top100;
  final List<Json>? libraryRows;
  final Map<int, String> statuses;
  final Future<void> Function()? refresh;
  final String emptyLabel;
  bool get library => libraryRows != null;

  const _Pages({
    super.key,
    this.path = '',
    this.query = const {},
    this.grid = false,
    this.top100 = false,
    this.libraryRows,
    this.statuses = const {},
    this.refresh,
    this.emptyLabel = 'No results',
  });
  @override
  State<_Pages> createState() => _PagesState();
}

class _PagesState extends State<_Pages> {
  final fetched = <Json>[];
  List<Json> get items => widget.libraryRows ?? fetched;
  final scroll = ScrollController();
  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  int page = 1;
  bool more = true, busy = false;
  Object? error;
  @override
  void initState() {
    super.initState();
    if (widget.library) {
      more = false;
      return;
    }
    scroll.addListener(() {
      if (scroll.position.extentAfter < 300 &&
          scroll.offset > 0 &&
          more &&
          !busy &&
          error == null) {
        fetch();
      }
    });
    fetch();
  }

  Future<void> fetch({bool reset = false}) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
      if (reset) {
        page = 1;
        items.clear();
        more = true;
      }
    });
    try {
      final result = await mangaBaka.request(
        widget.path,
        query: {
          ...widget.query,
          'page': '$page',
          'limit': widget.top100 ? '25' : '30',
        },
      );
      if (!mounted) return;
      final batch = rows(result['data']).where(_allowed);
      items.addAll(widget.top100 ? batch.take(100 - items.length) : batch);
      more =
          result['pagination']?['next'] != null &&
          (!widget.top100 || items.length < 100);
      page++;
    } catch (e) {
      error = e;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  final updating = <int>{};
  Future<void> changeEntry(Json row, {bool quick = false}) async {
    final series = object(row['series']);
    final id = series['id'] as int;
    if (!updating.add(id)) return;
    try {
      final current = await mangaBaka.entry(id);
      if (!mounted || ModalRoute.of(context)?.isCurrent == false) return;
      if (quick &&
          current != null &&
          const ['reading', 'rereading'].contains(current['state'])) {
        final previous = current['progress_chapter'] as num? ?? 0;
        final total = series['total_chapters'] as num?;
        final known = total != null && total > 0 && total <= 10000;
        final next = known && previous + 1 >= total
            ? (previous >= total ? previous : total)
            : (previous + 1).clamp(0, 10000);
        final complete = known && next >= total;
        if (!complete && next <= previous) return;
        final patch = <String, dynamic>{
          'progress_chapter': next,
          if (complete) 'state': 'completed',
        };
        await mangaBaka.request(
          '/v1/my/library/$id',
          method: 'PATCH',
          body: patch,
        );
        mangaBaka.entryChanged(id, patch);
        if (mounted) {
          if (next > previous) SoundPlayer.listProgress();
          if (complete) showThadamConfetti(context);
          _showChapterToast(context, series, next);
        }
        return;
      }
      await _edit(context, series, current);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(problem(e))));
      }
    } finally {
      updating.remove(id);
    }
  }

  Widget tile(Json row, AppListStyle style) {
    if (!widget.library) {
      if (!SettingsManager().minimalDesign &&
          style == AppListStyle.coverOnlyGrid) {
        return GestureDetector(
          onTap: () => _open(context, _Details(row)),
          child: _poster(row),
        );
      }
      return _card(
        context,
        row,
        grid: widget.grid,
        browse: true,
        listStatus: widget.statuses[row['id']],
      );
    }
    final series = object(row['series']);
    final entry = object(row['entry']);
    final item = _item(series);
    final progress = entry['progress_chapter'] as num? ?? 0;
    final total = series['total_chapters'] as num?;
    return MediaListCard(
      key: ValueKey(item.id),
      chapterCounts: (progress: progress, total: total),
      style: style,
      entry: MediaListEntry(
        id: entry['id'] ?? item.id,
        mediaId: item.id,
        title: item.title,
        type: 'MANGA',
        coverImage: item.coverImage,
        isAdult: item.isAdult,
        isPrivate: entry['is_private'] == true,
        status: _cardStates[entry['state']] ?? 'CURRENT',
        score: (entry['rating'] as num? ?? 0) / 10,
        progress: progress.toInt(),
        chapters: total?.ceil(),
        volumes: (series['final_volume'] as num?)?.ceil(),
        progressVolumes: (entry['progress_volume'] as num? ?? 0).toInt(),
        repeat: entry['number_of_rereads'] ?? 0,
      ),
      onTap: () => _open(context, _Details(series)),
      onLongPress: () => changeEntry(row),
      onStatusSelect: () => changeEntry(row),
      onIncrement: () => changeEntry(row, quick: true),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = SettingsManager();
    final preferred = widget.library
        ? settings.resolvedMangaListStyle
        : settings.resolvedBrowseListStyle;
    final style = preferred.isGrid == widget.grid
        ? preferred
        : widget.grid
        ? AppListStyle.compactGrid
        : AppListStyle.compact;
    final columns = widget.library
        ? settings.resolvedMangaGridColumnCount
        : settings.resolvedBrowseGridColumnCount;
    final width = MediaQuery.sizeOf(context).width - 32;
    final count = columns > 0
        ? columns
        : widget.library
        ? 3
        : (width / 115).round().clamp(2, 7);
    final extent =
        (width - (count - 1) * 12) / count / BrowseMediaCard.posterRatio +
        BrowseMediaCard.titleHeight(context) +
        6;
    final results = ThadamRefreshIndicator(
      onRefresh: widget.refresh ?? () => fetch(reset: true),
      child: CustomScrollView(
        controller: scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: widget.library
                ? (widget.grid
                      ? const EdgeInsets.fromLTRB(12, 12, 12, 0)
                      : const EdgeInsets.only(top: 4))
                : const EdgeInsets.fromLTRB(16, 12, 16, 0),
            sliver: widget.grid
                ? SliverGrid.builder(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: count,
                      mainAxisExtent:
                          widget.library || style == AppListStyle.coverOnlyGrid
                          ? null
                          : extent,
                      childAspectRatio: style == AppListStyle.coverOnlyGrid
                          ? 0.68
                          : 0.52,
                      crossAxisSpacing: widget.library ? 8 : 12,
                      mainAxisSpacing: widget.library ? 12 : 14,
                    ),
                    itemCount: items.length,
                    itemBuilder: (_, i) => tile(items[i], style),
                  )
                : SliverList.builder(
                    itemCount: items.length,
                    itemBuilder: (_, i) => tile(items[i], style),
                  ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: _padding,
              child: Center(
                child: busy
                    ? const ThadamSpinner()
                    : error != null
                    ? _retry(error, fetch)
                    : more
                    ? TextButton(
                        onPressed: fetch,
                        child: const Text('Load more'),
                      )
                    : items.isEmpty
                    ? Text(widget.emptyLabel)
                    : const SizedBox.shrink(),
              ),
            ),
          ),
        ],
      ),
    );

    final colors = context.thadamColors;
    final inset = context.bottomBarPadding;
    return Stack(
      fit: StackFit.expand,
      children: [
        results,
        Positioned(
          right: 16,
          bottom: 16 + (inset > 20 ? inset - 20 : 12),
          child: ListenableBuilder(
            listenable: scroll,
            builder: (context, _) {
              final visible =
                  scroll.positions.length == 1 && scroll.offset > 240;
              return IgnorePointer(
                ignoring: !visible,
                child: AnimatedSlide(
                  duration: AppMotion.duration(AppMotion.fast),
                  offset: visible ? Offset.zero : const Offset(0, 1.6),
                  child: AnimatedOpacity(
                    duration: AppMotion.duration(AppMotion.fast),
                    opacity: visible ? 1 : 0,
                    child: FloatingActionButton.small(
                      heroTag: null,
                      tooltip: 'Back to top',
                      onPressed: visible
                          ? () => AppMotion.backToTop(scroll)
                          : null,
                      backgroundColor: colors.accent,
                      foregroundColor: colors.surface,
                      child: const Icon(LucideIcons.arrow_up, size: 26),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
