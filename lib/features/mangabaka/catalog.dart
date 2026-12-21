part of 'shell.dart';

const _formats = {
  'manga': 'Manga',
  'manhwa': 'Manhwa',
  'manhua': 'Manhua',
  'oel': 'OEL',
  'novel': 'Novel',
  'other': 'Other',
};
const _states = {
  'reading': 'Reading',
  'plan_to_read': 'Plan to Read',
  'considering': 'Considering',
  'completed': 'Completed',
  'paused': 'Paused',
  'dropped': 'Dropped',
  'rereading': 'Rereading',
};
const _tabs = {'ALL': 'All', ..._states};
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
  'score_desc': 'Top rated',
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

Widget _card(BuildContext context, Json row, {bool grid = true}) {
  final series = object(row['series'] ?? row);
  final entry = object(row['entry']);
  final format = _formats[series['type']];
  final status = _states[entry['state']];
  final settings = SettingsManager();
  final progress = settings.showProgressInList
      ? entry['progress_chapter']
      : null;
  final score = entry.isEmpty
      ? series['rating']
      : settings.showScoreInList
      ? entry['rating']
      : null;
  final label = [?status, if (progress != null) 'Ch. $progress'].join(' · ');
  void open() => _open(context, _Details(series));
  if (!grid) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: _poster(series, width: 38),
      title: Text(_title(series), maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        [
          format,
          _publication[series['status']],
          if (label.isNotEmpty) label,
          row['note'],
        ].whereType<String>().join(' · '),
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: const Icon(LucideIcons.chevron_right, size: 16),
      onTap: open,
    );
  }
  return BrowseMediaCard(
    item: MediaItem(
      id: series['id'],
      title: _title(series),
      type: 'MANGA',
      format: format,
      coverImage: _cover(series),
      isAdult: _adult(series),
      averageScore: (score as num?)?.toDouble(),
    ),
    countLabel: label.isEmpty ? null : label,
    onTap: open,
  );
}

class _Home extends StatelessWidget {
  const _Home();
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.thadamColors.background,
    appBar: _bar(context, 'MangaBaka', [
      IconButton(
        tooltip: 'Settings',
        icon: const Icon(LucideIcons.settings),
        onPressed: () => _open(context, const SettingsHubScreen()),
      ),
    ]),
    body: ListView(
      padding: const EdgeInsets.only(bottom: 110),
      children: [
        for (final type in _formats.keys.take(5)) ...[
          ListTile(
            title: _heading(context, _formats[type]!),
            trailing: const Icon(LucideIcons.chevron_right),
            onTap: () => _open(context, _Catalog(initialType: type)),
          ),
          SizedBox(
            height: 182 + BrowseMediaCard.titleHeight(context) + 6,
            child: _Load(
              () => mangaBaka.request(
                '/v2/series/search',
                query: {
                  'type': type,
                  'sort_by': 'popularity_desc',
                  'limit': '12',
                  ..._ratings,
                },
              ),
              (result, reload) {
                final items = rows(result['data']).where(_allowed).toList();
                if (items.isEmpty) {
                  return const Center(child: Text('No titles found'));
                }
                return ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (context, i) =>
                      SizedBox(width: 120, child: _card(context, items[i])),
                );
              },
            ),
          ),
        ],
      ],
    ),
  );
}

class _Catalog extends StatefulWidget {
  final bool library;
  final String? initialType;
  final Json? list;
  const _Catalog({this.library = false, this.initialType, this.list});
  @override
  State<_Catalog> createState() => _CatalogState();
}

class _CatalogState extends State<_Catalog>
    with SingleTickerProviderStateMixin {
  late final tabs = TabController(length: _tabs.length, vsync: this);
  final search = TextEditingController();
  final focus = FocusNode();
  @override
  void initState() {
    super.initState();
    if (!widget.library && SettingsManager().autoFocusBrowseSearch) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && ModalRoute.of(context)?.isCurrent == true) {
          focus.requestFocus();
        }
      });
    }
  }

  Timer? timer;
  String query = '';
  late String? type = widget.initialType;
  String? publication, sort;
  late bool grid =
      (widget.library
              ? SettingsManager().resolvedMangaListStyle
              : SettingsManager().resolvedBrowseListStyle)
          .isGrid;
  @override
  void dispose() {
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

  Widget filter(
    String label,
    String? value,
    Map<String, String> options,
    ValueChanged<String?> update,
  ) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: PopupMenuButton<String>(
      onSelected: (v) => setState(() => update(v.isEmpty ? null : v)),
      itemBuilder: (_) => [
        for (final option in {'': label, ...options}.entries)
          CheckedPopupMenuItem(
            value: option.key,
            checked: option.key == (value ?? ''),
            child: Text(option.value),
          ),
      ],
      child: IgnorePointer(
        child: ThadamOutlineChip(
          label: options[value] ?? label,
          selected: value != null,
          vibrant: true,
          icon: LucideIcons.chevron_down,
        ),
      ),
    ),
  );
  Widget results(String state) {
    final library = widget.library;
    final params = <String, dynamic>{
      if (query.isNotEmpty) 'q': query,
      if (type != null) 'type': type,
      if (publication != null) 'status': publication,
      if (state != 'ALL') 'state': state,
      if (widget.list != null) 'list': widget.list!['id'].toString(),
      'sort_by':
          sort ??
          (library
              ? 'updated_at_desc'
              : query.isEmpty
              ? 'popularity_desc'
              : 'relevance_desc'),
      ..._ratings,
    };
    return ValueListenableBuilder(
      valueListenable: mangaBaka.revision,
      builder: (context, rev, _) => _Pages(
        key: ValueKey((
          state,
          query,
          type,
          publication,
          sort,
          library ? rev : 0,
        )),
        path: library ? '/v2/my/library' : '/v2/series/search',
        query: params,
        grid: grid,
        library: library,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final library = widget.library;
    return Scaffold(
      backgroundColor: context.thadamColors.background,
      appBar: _bar(
        context,
        widget.list?['name'] ?? (library ? 'My Library' : 'Browse'),
        [
          if (library && widget.list == null && mangaBaka.connected) ...[
            IconButton(
              tooltip: 'My Lists',
              onPressed: () => _open(context, const _Lists()),
              icon: const Icon(LucideIcons.list),
            ),
            IconButton(
              tooltip: 'My Stacks',
              onPressed: () => _open(context, const _Stacks()),
              icon: const Icon(LucideIcons.layers),
            ),
          ],
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: ThadamIconToggle(
              first: (LucideIcons.layout_grid, 'Card view'),
              second: (LucideIcons.list, 'List view'),
              firstSelected: grid,
              onChanged: (v) => setState(() => grid = v),
            ),
          ),
        ],
      ),
      body: library && !mangaBaka.connected
          ? _connect(context)
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                  child: ThadamSearchField(
                    hint: library ? 'Search library' : 'Search MangaBaka',
                    controller: search,
                    focusNode: focus,
                    onChanged: changed,
                    onClear: () {
                      search.clear();
                      changed('');
                    },
                  ),
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      filter('Format', type, _formats, (v) => type = v),
                      filter(
                        'Publication',
                        publication,
                        _publication,
                        (v) => publication = v,
                      ),
                      filter(
                        'Sort',
                        sort,
                        library ? _librarySorts : _sorts,
                        (v) => sort = v,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                if (library)
                  Padding(
                    padding: const EdgeInsets.only(left: 16),
                    child: ThadamListTabBar(
                      controller: tabs,
                      statuses: _tabs.keys.toList(),
                      statusLabels: _tabs,
                      icons: const {
                        'reading': LucideIcons.play,
                        'plan_to_read': LucideIcons.clock,
                        'considering': LucideIcons.bookmark,
                        'completed': LucideIcons.circle_check,
                        'paused': LucideIcons.pause,
                        'dropped': LucideIcons.x,
                        'rereading': LucideIcons.repeat_2,
                      },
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
                Expanded(
                  child: library
                      ? TabBarView(
                          controller: tabs,
                          children: [
                            for (final state in _tabs.keys) results(state),
                          ],
                        )
                      : results('ALL'),
                ),
              ],
            ),
    );
  }
}

class _Pages extends StatefulWidget {
  final String path;
  final Json query;
  final bool grid, library;
  final Widget Function(Json)? tile;
  const _Pages({
    super.key,
    required this.path,
    this.query = const {},
    this.grid = false,
    this.library = false,
    this.tile,
  });
  @override
  State<_Pages> createState() => _PagesState();
}

class _PagesState extends State<_Pages> {
  final items = <Json>[];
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
        query: {...widget.query, 'page': '$page', 'limit': '30'},
      );
      if (!mounted) return;
      items.addAll(
        rows(result['data']).where(
          (row) =>
              _allowed(object(row['series'] ?? row)) &&
              (!widget.library || row['series'] != null),
        ),
      );
      more = result['pagination']?['next'] != null;
      page++;
    } catch (e) {
      error = e;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = SettingsManager();
    final columns = widget.library
        ? settings.resolvedMangaGridColumnCount
        : settings.resolvedBrowseGridColumnCount;
    final width = MediaQuery.sizeOf(context).width - 32;
    final count = columns > 0 ? columns : (width / 115).round().clamp(2, 7);
    final extent =
        (width - (count - 1) * 12) / count / BrowseMediaCard.posterRatio +
        BrowseMediaCard.titleHeight(context) +
        6;
    return ThadamRefreshIndicator(
      onRefresh: () => fetch(reset: true),
      child: CustomScrollView(
        controller: scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            sliver: widget.grid
                ? SliverGrid.builder(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: count,
                      mainAxisExtent: extent,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 14,
                    ),
                    itemCount: items.length,
                    itemBuilder: (_, i) => _card(context, items[i]),
                  )
                : SliverList.builder(
                    itemCount: items.length,
                    itemBuilder: (_, i) =>
                        widget.tile?.call(items[i]) ??
                        _card(context, items[i], grid: false),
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
                    ? const Text('No results')
                    : const SizedBox.shrink(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
