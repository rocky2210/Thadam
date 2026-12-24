part of 'shell.dart';

CastProfile _malProfile(Json person, String role, {bool character = false}) {
  final id = person['mal_id'];
  final path = character ? 'characters' : 'people';
  return CastProfile(
    name: person['name'] ?? 'Unknown',
    role: role,
    image: _image(person),
    source: 'MyAnimeList',
    url:
        person['url'] ??
        (id is int
            ? 'https://myanimelist.net/${character ? 'character' : 'people'}/$id'
            : null),
    load: id is! int
        ? null
        : () async {
            final response = await catalog.get('$path/$id/full');
            final data = object(response['data']);
            final birthday = data['birthday']?.toString().split('T').first;
            return CastBio(
              image: _image(data),
              description: data['about'],
              facts: [
                if (data['name_kanji'] != null) data['name_kanji'],
                if (birthday != null) 'Born $birthday',
                if (data['favorites'] != null) "${data['favorites']} favorites",
                if (data['nicknames'] is List)
                  ...(data['nicknames'] as List).whereType<String>(),
              ],
              works: {
                for (final field in ['anime', 'manga', 'voices'])
                  for (final credit in rows(data[field]))
                    if ((credit['anime'] ?? credit['manga'])?['title']
                        case final String title)
                      title,
              },
            );
          },
  );
}

String _image(Json value) {
  final jpg = object(value['images']?['jpg']);
  return jpg['large_image_url'] ??
      jpg['image_url'] ??
      value['images']?['webp']?['image_url'] ??
      '';
}

Future<void> _link(BuildContext context, dynamic raw) async {
  final uri = Uri.tryParse(raw?.toString() ?? '');
  if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return;
  try {
    if (await launchUrl(uri, mode: LaunchMode.inAppBrowserView)) return;
  } on Exception {
    /* Show feedback below. */
  }
  if (context.mounted) _toast(context, 'Could not open link');
}

AnimeEpisode _episode(Json row) {
  final image = _image(row);
  final duration = row['duration'];
  final aired = DateTime.tryParse(row['aired'] ?? '');
  return AnimeEpisode.fromJson({
    ...row,
    'thumbnail': image.isEmpty ? null : image,
    'duration': duration is num && duration > 0
        ? (duration / 60).round()
        : null,
    'aired': aired?.toIso8601String().split('T').first,
    if (row['recap'] == true) 'site': 'Recap',
  });
}

Widget _activityRow(BuildContext context, Json row) {
  final user = object(row['user']);
  final status = row['status']?.toString() ?? 'Updated';
  final key = switch (status.toLowerCase().replaceAll(' ', '_')) {
    'watching' || 'reading' => 'CURRENT',
    'completed' => 'COMPLETED',
    'on_hold' => 'PAUSED',
    'dropped' => 'DROPPED',
    'rewatching' || 'rereading' => 'REPEATING',
    _ => 'PLANNING',
  };
  String progress(String key, String total) =>
      "${row[key]}${row[total] == null ? '' : ' / ${row[total]}'}";
  final text = [
    status,
    if (row['episodes_seen'] != null)
      "EP ${progress('episodes_seen', 'episodes_total')}",
    if (row['chapters_read'] != null)
      "CH ${progress('chapters_read', 'chapters_total')}",
    if (row['volumes_read'] != null)
      "Vol ${progress('volumes_read', 'volumes_total')}",
    if ((row['score'] as num? ?? 0) > 0) "★ ${row['score']}",
  ].join(' · ');
  return ActivitySurface(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        ActivityHeader(
          name: user['username'] ?? 'MyAnimeList user',
          avatar: _image(user),
          createdAt: DateTime.tryParse(row['date'] ?? '')?.toLocal(),
        ),
        ActivityStatusBand(
          color: context.thadamColors.forStatus(key),
          child: Text(text),
        ),
      ],
    ),
  );
}

class _Information extends StatefulWidget {
  const _Information(this.data, this.item, this.titles, this.copy, this.entry);
  final Json data;
  final MediaItem item;
  final Set<String> titles;
  final ValueChanged<String> copy;
  final Future<Json?> Function() entry;
  @override
  State<_Information> createState() => _InformationState();
}

class _InformationState extends State<_Information>
    with AutomaticKeepAliveClientMixin {
  bool expanded = false;
  @override
  bool get wantKeepAlive => true;
  @override
  Widget build(BuildContext context) {
    super.build(context);
    final colors = context.thadamColors;
    final data = widget.data;
    final item = widget.item;
    final anime = item.type == 'ANIME';
    final synopsis = (data['synopsis'] as String? ?? '').trim();
    final titles = widget.titles.where(
      (t) => t != item.title && t.trim().isNotEmpty,
    );
    final info = <String, dynamic>{
      'Format': item.format,
      'Status': item.status,
      'Source': data['source'],
      if (anime) 'Episodes': item.episodes,
      if (!anime) 'Chapters': item.chapters,
      if (!anime) 'Volumes': data['volumes'],
      'Episode duration': data['duration'],
      if (data['season'] != null)
        'Season': "${_label(data['season'])} ${data['year'] ?? ''}",
      anime ? 'Aired' : 'Published':
          data[anime ? 'aired' : 'published']?['string'],
      'Broadcast': data['broadcast']?['string'],
      'Rating': data['rating'],
    };
    final bodyStyle = AppTypography.sans(
      color: colors.text,
      fontSize: 15,
      height: 1.55,
    );
    bool hasUrl(Json link) =>
        link['url'] is String && (link['url'] as String).trim().isNotEmpty;
    Widget chips(
      String title,
      List<Widget> children, {
      double headingGap = 8,
    }) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title.isNotEmpty) ...[
            Text(
              title,
              style: AppTypography.display(color: colors.text, fontSize: 15),
            ),
            SizedBox(height: headingGap),
          ],
          Wrap(spacing: 6, runSpacing: 6, children: children),
        ],
      ),
    );
    Widget genre(Json g, {bool compact = true}) => ThadamOutlineChip(
      label: g['name'] ?? '',
      compact: compact,
      onTap: g['mal_id'] is! int
          ? null
          : () =>
                _open(context, _Catalog(initialAnime: anime, initialGenre: g)),
    );
    final tags = [...rows(data['themes']), ...rows(data['demographics'])];
    return ListView(
      key: PageStorageKey('information-${item.id}'),
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        if (rows(data['genres']).isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: colors.minimal
                ? detailGenres(colors, [
                    for (final g in rows(data['genres']))
                      (
                        (g['name'] ?? '').toString(),
                        g['mal_id'] is! int
                            ? null
                            : () => _open(
                                context,
                                _Catalog(initialAnime: anime, initialGenre: g),
                              ),
                      ),
                  ])
                : Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final g in rows(data['genres']))
                        genre(g, compact: false),
                    ],
                  ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Synopsis',
                style: AppTypography.display(color: colors.text, fontSize: 18),
              ),
              const SizedBox(height: 8),
              LayoutBuilder(
                builder: (context, bounds) {
                  final painter = TextPainter(
                    text: TextSpan(text: synopsis, style: bodyStyle),
                    textScaler: MediaQuery.textScalerOf(context),
                    textDirection: Directionality.of(context),
                    maxLines: 3,
                  )..layout(maxWidth: bounds.maxWidth);
                  final overflow = painter.didExceedMaxLines;
                  painter.dispose();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        synopsis.isEmpty ? 'No synopsis available.' : synopsis,
                        style: bodyStyle,
                        maxLines: expanded ? null : 3,
                        overflow: expanded
                            ? TextOverflow.visible
                            : TextOverflow.ellipsis,
                      ),
                      if (overflow)
                        TextButton.icon(
                          onPressed: () => setState(() => expanded = !expanded),
                          icon: Icon(
                            expanded
                                ? LucideIcons.chevron_up
                                : LucideIcons.chevron_down,
                            size: 16,
                          ),
                          label: Text(expanded ? 'Show less' : 'Read more'),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        if (malClient.connected)
          ValueListenableBuilder(
            valueListenable: malClient.changes,
            builder: (context, _, _) => FutureBuilder<Json?>(
              future: widget.entry(),
              builder: (context, snapshot) {
                final entry = snapshot.data;
                if (entry == null) return const SizedBox.shrink();
                final total = anime ? item.episodes : item.chapters;
                return detailInfoCards(colors, 'My progress', [
                  ('Status', _states(anime)[_status(entry, anime)]!),
                  (
                    anime ? 'Episodes watched' : 'Chapters read',
                    '${_progress(entry, anime)}${total == null ? '' : ' / $total'}',
                  ),
                  if (!anime)
                    ('Volumes read', "${entry['num_volumes_read'] ?? 0}"),
                  if ((entry['score'] ?? 0) > 0)
                    ('My score', "${entry['score']} / 10"),
                ]);
              },
            ),
          ),
        detailInfoCards(colors, 'Series information', [
          for (final e in info.entries)
            if (e.value != null) (e.key, e.value.toString()),
        ]),
        for (final key in [
          'studios',
          'authors',
          'producers',
          'serializations',
          'licensors',
        ])
          if (rows(data[key]).isNotEmpty)
            chips(_label(key), [
              for (final r in rows(data[key]))
                ThadamOutlineChip(
                  compact: true,
                  label: r['name'] ?? '',
                  onTap: () => key == 'authors'
                      ? _malProfile(r, 'Author').open(context)
                      : _link(context, r['url']),
                ),
            ]),
        if (tags.isNotEmpty) chips('Tags', tags.map(genre).toList()),
        if (titles.isNotEmpty)
          chips('Alternative titles', [
            for (final title in titles)
              ThadamOutlineChip(
                compact: true,
                label: title,
                onTap: () => widget.copy(title),
              ),
          ]),
        if ((data['background'] ?? '').toString().trim().isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Background',
                  style: AppTypography.display(
                    color: colors.text,
                    fontSize: 18,
                  ),
                ),
                const SizedBox(height: 8),
                SelectableText(data['background'], style: bodyStyle),
              ],
            ),
          ),
        for (final key in ['streaming', 'external'])
          if (rows(data[key]).any(hasUrl))
            chips(key == 'streaming' ? 'Watch online' : 'External links', [
              for (final link in rows(data[key]).where(hasUrl))
                ThadamOutlineChip(
                  compact: true,
                  icon: key == 'streaming'
                      ? LucideIcons.play
                      : LucideIcons.external_link,
                  label:
                      link['name'] ?? Uri.tryParse(link['url'])?.host ?? 'Link',
                  onTap: () => _link(context, link['url']),
                ),
            ], headingGap: 10),
      ],
    );
  }
}

Widget _detailItems(
  bool grid,
  int count,
  IndexedWidgetBuilder builder, {
  bool related = false,
}) {
  if (!grid) return SliverList.builder(itemCount: count, itemBuilder: builder);
  return SliverPadding(
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
    sliver: SliverGrid.builder(
      itemCount: count,
      itemBuilder: builder,
      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 170,
        crossAxisSpacing: 10,
        mainAxisSpacing: related ? 12 : 10,
        childAspectRatio: .7,
        mainAxisExtent: related ? 228 : null,
      ),
    ),
  );
}

class _Characters extends StatefulWidget {
  const _Characters(this.item, this.data);
  final MediaItem item;
  final Json data;
  @override
  State<_Characters> createState() => _CharactersState();
}

class _CharactersState extends State<_Characters>
    with AutomaticKeepAliveClientMixin {
  bool grid = true;
  @override
  bool get wantKeepAlive => true;
  Future<List<Json>> credits(List<Json> cast) async {
    final people = <int, Json>{};
    for (final c in cast) {
      for (final actor in rows(c['voice_actors'])) {
        final person = object(actor['person']);
        if (person['mal_id'] is int) {
          people[person['mal_id']] = {
            ...person,
            'role': actor['language'] == null
                ? 'Voice actor'
                : "Voice · ${actor['language']}",
          };
        }
      }
    }
    if (widget.item.type == 'ANIME') {
      try {
        final result = await catalog.get('anime/${widget.item.id}/staff');
        for (final r in rows(result['data'])) {
          final person = object(r['person']);
          if (person['mal_id'] is int) {
            people.putIfAbsent(
              person['mal_id'],
              () => {
                ...person,
                'role': r['positions'] is List
                    ? (r['positions'] as List).join(', ')
                    : 'Staff',
              },
            );
          }
        }
      } on MyAnimeListError {
        /* The voice cast can still be shown. */
      }
    } else {
      for (final person in rows(widget.data['authors'])) {
        if (person['mal_id'] is int) {
          people[person['mal_id']] = {...person, 'role': 'Author'};
        }
      }
    }
    return people.values.toList();
  }

  Widget people(List<Json> entries) =>
      _detailItems(grid, entries.length, (context, index) {
        final r = entries[index];
        final person = object(r['character'] ?? r);
        return detailPersonCard(
          context.thadamColors,
          name: person['name'] ?? 'Unknown',
          image: _image(person),
          subtitle: r['role'] ?? 'Character',
          grid: grid,
          onTap: () => _malProfile(
            person,
            r['role'] ?? 'Character',
            character: r['character'] != null,
          ).open(context),
        );
      });
  @override
  Widget build(BuildContext context) {
    super.build(context);
    final colors = context.thadamColors;
    return _Load(
      () => catalog.get(
        '${_kind(widget.item.type == 'ANIME')}/${widget.item.id}/characters',
      ),
      (result, _) {
        final cast = rows(result['data']);
        return CustomScrollView(
          key: PageStorageKey(('characters', grid)),
          slivers: [
            detailViewModeHeader(
              colors,
              'Characters',
              grid,
              (v) => setState(() => grid = v),
            ),
            if (cast.isEmpty)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('No characters listed'),
                ),
              )
            else
              people(cast),
            _Credits(load: () => credits(cast), buildPeople: people),
            const SliverToBoxAdapter(child: SizedBox(height: 32)),
          ],
        );
      },
    );
  }
}

class _Credits extends StatefulWidget {
  const _Credits({required this.load, required this.buildPeople});
  final Future<List<Json>> Function() load;
  final Widget Function(List<Json>) buildPeople;
  @override
  State<_Credits> createState() => _CreditsState();
}

class _CreditsState extends State<_Credits> {
  late final future = widget.load();
  @override
  Widget build(BuildContext context) => FutureBuilder<List<Json>>(
    future: future,
    builder: (context, snapshot) {
      final entries = snapshot.data;
      if (entries == null || entries.isEmpty) return const SliverToBoxAdapter();
      return SliverMainAxisGroup(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _heading(
                context,
                entries.any((r) => r['role'].toString().startsWith('Voice'))
                    ? 'Voice actors & staff'
                    : 'Staff',
              ),
            ),
          ),
          widget.buildPeople(entries),
        ],
      );
    },
  );
}

class _Related extends StatefulWidget {
  const _Related(this.groups);
  final List<Json> groups;
  @override
  State<_Related> createState() => _RelatedState();
}

class _RelatedState extends State<_Related> with AutomaticKeepAliveClientMixin {
  bool grid = true;
  @override
  bool get wantKeepAlive => true;
  final details = <(String, int), MediaItem>{};
  late final entries = [
    for (final group in widget.groups)
      for (final row in rows(group['entry']))
        if (['anime', 'manga'].contains(row['type']) && row['mal_id'] is int)
          {...row, 'relation': group['relation']},
  ];
  bool loading = true;
  bool failed = false;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final settings = SettingsManager();
    for (final kind in ['anime', 'manga']) {
      final ids = [
        for (final r in entries)
          if (r['type'] == kind &&
              (_image(r).isEmpty ||
                  !settings.showAdultContent ||
                  settings.blurAdultContent))
            r['mal_id'] as int,
      ];
      for (int i = 0; i < ids.length; i += 100) {
        if (!mounted) return;
        try {
          final result = await catalog.get(
            kind,
            query: {
              'ids': ids.skip(i).take(100).join(','),
              'limit': '100',
              ..._safe,
            },
          );
          for (final item in _items(result, kind == 'anime')) {
            details[(kind, item.id)] = item;
          }
        } on MyAnimeListError {
          failed = true;
        }
      }
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final colors = context.thadamColors;
    final groups = {
      for (final label in [
        'Sources & adaptations',
        'Prequels & sequels',
        'Other related titles',
      ])
        label: <(MediaItem, String)>[],
    };
    for (final row in entries) {
      final kind = row['type'] as String;
      final id = row['mal_id'] as int;
      final item =
          details[(kind, id)] ??
          MediaItem(
            id: id,
            type: kind.toUpperCase(),
            title: row['name'] ?? 'Untitled',
            coverImage: _image(row),
            format: row['media_type'] ?? _label(kind),
          );
      if (!SettingsManager().allowsMedia(item.isAdult)) continue;
      final relation = row['relation'] as String? ?? 'Related';
      final group = switch (relation.toLowerCase()) {
        'source' || 'adaptation' => 'Sources & adaptations',
        'prequel' || 'sequel' => 'Prequels & sequels',
        _ => 'Other related titles',
      };
      groups[group]!.add((item, relation));
    }
    final empty = groups.values.every((g) => g.isEmpty);
    return CustomScrollView(
      key: PageStorageKey(('related', grid)),
      slivers: [
        detailViewModeHeader(
          colors,
          'Related',
          grid,
          (v) => setState(() => grid = v),
        ),
        if (loading && empty)
          const SliverToBoxAdapter(child: Center(child: ThadamSpinner()))
        else if (empty && !failed)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('No related titles available.'),
            ),
          ),
        for (final group in groups.entries)
          if (group.value.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Text(
                  group.key,
                  style: AppTypography.display(
                    color: colors.text,
                    fontSize: 17,
                  ),
                ),
              ),
            ),
            _detailItems(grid, group.value.length, (context, index) {
              final (item, relation) = group.value[index];
              return detailRelationCard(
                colors,
                relTitle: item.title,
                relType: relation,
                relCover: item.coverImage,
                isAdult: item.isAdult,
                format: item.format ?? '',
                grid: grid,
                onTap: () => _details(context, item),
              );
            }, related: true),
          ],
        if (failed && !loading)
          SliverToBoxAdapter(
            child: TextButton(
              onPressed: () {
                setState(() {
                  loading = true;
                  failed = false;
                });
                load();
              },
              child: const Text('Retry related title details'),
            ),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 32)),
      ],
    );
  }
}
