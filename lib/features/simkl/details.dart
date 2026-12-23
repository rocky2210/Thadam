part of 'shell.dart';

typedef _Seasons = Map<int, List<Episode>>;
Future<_Seasons> _seasons(TitleData t) async {
  final result = <int, List<Episode>>{};
  if (t.kind != Kind.movies) {
    for (final ep in await simkl.episodes(t)) {
      (result[ep.key.$1] ??= []).add(ep);
    }
  }
  return result;
}

class _Details extends StatefulWidget {
  const _Details(this.initial);
  final TitleData initial;
  @override
  State<_Details> createState() => _DetailsState();
}

class _DetailsState extends State<_Details>
    with TickerProviderStateMixin, EpisodeLayout<_Details> {
  late final series = widget.initial.kind != Kind.movies;
  TabController? controller;
  int? season;
  @override
  String? get episodePoster => widget.initial.media.coverImage;
  @override
  bool? get adultEpisodes => widget.initial.media.isAdult;
  @override
  String? get episodeSource => 'Simkl';
  void updateView(VoidCallback change) => setState(change);
  void reloadExtra() => setState(() {
    extra = loadExtra();
    region = null;
  });
  final grids = <String, bool>{};
  String? region;
  late Future<TitleData> details = simkl.details(widget.initial);
  late Future<Metadata> extra = loadExtra();
  Future<Metadata> loadExtra() async {
    TitleData title;
    try {
      title = await details;
    } catch (_) {
      title = widget.initial;
    }
    return Metadata.load(title);
  }

  // The episode tab can stay offscreen until after this request completes.
  late Future<_Seasons> seasons = _seasons(widget.initial)..ignore();
  @override
  void dispose() {
    controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.thadamColors;
    return FutureBuilder<TitleData>(
      future: details,
      initialData: widget.initial,
      builder: (context, s) {
        final t = s.data ?? widget.initial;
        final m = t.media;
        if (!SettingsManager().allowsMedia(m.isAdult)) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('Hidden by content settings')),
          );
        }
        return ListenableBuilder(
          listenable: simkl,
          builder: (context, _) {
            final entry = simkl.entry(t);
            final sections = <String, Widget>{
              'Details': info(t, s),
              if (series)
                t.kind == Kind.tv ? 'Seasons' : 'Episodes': episodeTab(
                  t,
                  entry,
                ),
              'Videos': videos(t),
              'Cast': supplement((data) => cast(t, data)),
              if (rows(t.raw['relations']).isNotEmpty)
                'Relations': related(t, 'relations'),
              'Similar': related(t, 'similar'),
              if (rows(t.raw['users_recommendations']).isNotEmpty)
                'Recommendations': related(t, 'users_recommendations'),
              'Where to watch': supplement((data) => watch(t, data)),
              'Reviews': supplement((data) => reviews(t, data)),
              if (t.raw['ratings'] is Map || t.raw['users_stats'] is Map)
                'Statistics': stats(t),
            };
            if (controller?.length != sections.length) {
              final old = controller;
              controller = ThadamTabController(
                vsync: this,
                length: sections.length,
                initialIndex: (old?.index ?? 0).clamp(0, sections.length - 1),
              );
              old?.dispose();
            }
            final tabs = controller!;
            return Scaffold(
              backgroundColor: c.background,
              bottomNavigationBar: SafeArea(
                minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                    backgroundColor: c.accent,
                    foregroundColor: c.onAccent,
                  ),
                  icon: Icon(
                    entry == null ? LucideIcons.plus : LucideIcons.pencil,
                  ),
                  onPressed: () => _edit(context, t, seasons: seasons),
                  label: Text(
                    !simkl.connected
                        ? 'Connect Simkl'
                        : entry == null
                        ? 'Add to list'
                        : "${statusLabels[entry.status] ?? entry.status}${series ? ' · ${entry.count} EP' : ''}",
                  ),
                ),
              ),
              body: NestedScrollView(
                headerSliverBuilder: (context, scrolled) => [
                  SliverAppBar(
                    pinned: true,
                    title: const Text('Details'),
                    backgroundColor: c.background,
                    expandedHeight: 190,
                    actions: [
                      IconButton(
                        tooltip: 'Open on Simkl',
                        icon: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: .5),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            LucideIcons.external_link,
                            color: Colors.white,
                            size: 17,
                          ),
                        ),
                        onPressed: () => external(t.simklUrl.toString()),
                      ),
                    ],
                    flexibleSpace: detailBanner(
                      c,
                      m.coverImage,
                      bannerUrl: m.bannerImage,
                      adult: m.isAdult,
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 16,
                        children: [
                          detailCover(
                            c,
                            m.coverImage,
                            adult: m.isAdult,
                            anime: true,
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              spacing: 8,
                              children: [
                                copyableMediaTitle(
                                  context,
                                  t.title,
                                  style: AppTypography.display(
                                    color: c.text,
                                    fontSize: 21,
                                  ),
                                ),
                                Text(
                                  [
                                    t.kind.label,
                                    if (t.year.isNotEmpty) t.year,
                                    if (t.raw['runtime'] != null)
                                      "${t.raw['runtime']} min",
                                  ].join(' · '),
                                  style: TextStyle(color: c.textMuted),
                                ),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    if (m.averageScore != null)
                                      detailBadge(
                                        c,
                                        (m.averageScore! / 10).toStringAsFixed(
                                          1,
                                        ),
                                        c.star,
                                        LucideIcons.star,
                                      ),
                                    if (t.raw['status'] != null)
                                      detailBadge(
                                        c,
                                        t.raw['status'],
                                        c.accent,
                                        LucideIcons.circle,
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SliverPersistentHeader(
                    pinned: true,
                    delegate: detailTabs(
                      c,
                      sections.keys.toList(),
                      controller: tabs,
                    ),
                  ),
                ],
                body: TabBarView(
                  controller: tabs,
                  children: sections.values.toList(),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget info(TitleData t, AsyncSnapshot<TitleData> snapshot) {
    void openGenre(String genre) {
      _open(context, _genreBrowse(t.kind, genre));
    }

    final c = context.thadamColors;
    final data = t.raw;
    final names = rows(data['alt_titles'])
        .map((e) => e['name'])
        .whereType<String>()
        .where((n) => n != t.title)
        .toSet();
    final fields = <(String, String)>[
      (
        'Format',
        t.kind == Kind.anime
            ? (data['anime_type'] ?? 'Anime').toString().toUpperCase()
            : t.kind.label,
      ),
      if (data['runtime'] != null) ('Runtime', "${data['runtime']} min"),

      if (data['airs'] is Map && data['airs']['day'] != null)
        (
          'Airs',
          [
            data['airs']['day'],
            data['airs']['time'],
            data['airs']['timezone'],
          ].whereType<String>().join(' · '),
        ),
      for (final f in rows(data['franchises']))
        if (f['name'] != null) ('Franchise', f['name'].toString()),
      for (final f in const {
        'status': 'Status',
        'status_additional': 'Release status',
        'released': 'Release date',
        'first_aired': 'First aired',
        'last_aired': 'Last aired',
        'season_name_year': 'Season',
        'total_episodes': 'Episodes',
        'total_specials': 'Specials',
        'network': 'Network',

        'certification': 'Certification',

        'rank': 'Rank',
      }.entries)
        if (data[f.key] != null && data[f.key].toString().isNotEmpty)
          (f.value, data[f.key].toString()),
      for (final f in const {'budget': 'Budget', 'revenue': 'Revenue'}.entries)
        if ((integer(data[f.key]) ?? 0) > 0)
          (
            f.value,
            'USD ${MaterialLocalizations.of(context).formatDecimal(integer(data[f.key])!)}',
          ),
    ];
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        if (snapshot.hasError)
          _retry(
            () => setState(() {
              details = simkl.details(widget.initial);
              extra = loadExtra();
            }),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (t.genres.isNotEmpty)
                if (c.minimal)
                  detailGenres(c, [
                    for (final g in t.genres) (g, () => openGenre(g)),
                  ])
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final genre in t.genres)
                        ThadamOutlineChip(
                          label: genre,
                          onTap: () => openGenre(genre),
                        ),
                    ],
                  ),
              if (t.overview.isNotEmpty) ...[
                _heading(context, 'Synopsis'),
                Text(
                  t.overview,
                  style: AppTypography.sans(
                    color: c.text,
                    fontSize: 15,
                  ).copyWith(height: 1.5),
                ),
              ],
            ],
          ),
        ),
        if (series) progress(t),
        detailInfoCards(c, series ? 'Series info' : 'Movie info', fields),
        supplement((data) => moreInfo(t, data), inline: true),
        if (names.isNotEmpty)
          detailInfoCards(c, 'Other titles', [
            for (final n in names.take(8)) ('Title', n),
          ]),
      ],
    );
  }

  Widget related(TitleData t, String field) {
    final titles = rows(t.raw[field])
        .map(
          (r) => TitleData(switch (r['type']) {
            'movie' => Kind.movies,
            'anime' => Kind.anime,
            'tv' || 'show' => Kind.tv,
            _ => t.kind,
          }, r),
        )
        .where(
          (r) => r.id > 0 && SettingsManager().allowsMedia(r.media.isAdult),
        )
        .toList();
    return collection(field, titles.length, (index, grid) {
      final r = titles[index];
      return detailRelationCard(
        context.thadamColors,
        relTitle: r.title,
        relType: r.raw['relation_type'] ?? r.raw['users_percent'] ?? r.year,
        relCover: r.media.coverImage,
        isAdult: r.media.isAdult,
        format: r.media.format ?? '',
        formatLabel: r.kind.label,
        grid: grid,
        onTap: () => _open(context, _Details(r)),
      );
    });
  }

  Widget episodeTab(TitleData t, Entry? entry) => FutureBuilder<_Seasons>(
    future: seasons,
    builder: (context, s) {
      if (s.hasError) {
        return _retry(() => setState(() => seasons = _seasons(t)));
      }
      if (!s.hasData) return const Center(child: ThadamSpinner());
      final groups = s.requireData;
      if (groups.isEmpty) {
        return const Center(child: Text('No episodes announced'));
      }
      final number =
          (groups.containsKey(season) ? season : null) ??
          groups.keys
              .where(
                (n) => groups[n]!.any(
                  (e) => !(entry?.watched.contains(e.key) ?? false),
                ),
              )
              .firstOrNull ??
          groups.keys.last;
      final eps = groups[number]!;
      final watched = {
        for (final e in eps)
          if (entry?.watched.contains(e.key) ?? false) e.key.$2,
      };
      return CustomScrollView(
        slivers: [
          if (t.kind == Kind.tv)
            SliverToBoxAdapter(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: Row(
                  spacing: 8,
                  children: [
                    for (final n in groups.keys)
                      ThadamOutlineChip(
                        label: 'Season $n',
                        selected: n == number,
                        vibrant: true,
                        onTap: () => setState(() => season = n),
                      ),
                  ],
                ),
              ),
            ),
          ...episodeSlivers(
            context.thadamColors,
            [
              for (final ep in eps)
                AnimeEpisode(
                  number: ep.key.$2,
                  title: ep.title.isEmpty ? 'Episode ${ep.key.$2}' : ep.title,
                  description: ep.raw['description'],
                  thumbnail: ep.raw['img'],
                  score: ep.raw['ratings']?['imdb']?['rating']?.toString(),
                  airDateTime: ep.date?.toLocal(),
                  aired: ep.date == null
                      ? null
                      : MaterialLocalizations.of(
                          context,
                        ).formatMediumDate(ep.date!.toLocal()),
                ),
            ],
            watched.length,
            watchedNumbers: watched,
          ),
        ],
      );
    },
  );
}
