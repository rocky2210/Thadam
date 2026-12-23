part of 'shell.dart';

class _Details extends StatelessWidget {
  const _Details(this.preview);
  final MediaItem preview;
  @override
  Widget build(BuildContext context) {
    final anime = preview.type == 'ANIME';
    final kind = _kind(anime);
    final colors = context.thadamColors;
    return Scaffold(
      backgroundColor: colors.background,
      body: _Load(() => catalog.get('$kind/${preview.id}/full', query: _safe), (
        response,
        reload,
      ) {
        final data = object(response['data']);
        if (data['mal_id'] != preview.id) return _retry(null, reload);
        final item = _item(data, anime);
        if (!SettingsManager().allowsMedia(item.isAdult)) {
          return Scaffold(
            appBar: _bar(context, 'Details'),
            body: const Center(child: Text('Hidden by content settings.')),
          );
        }
        final titles = <String>{
          item.title,
          for (final row in rows(data['titles']))
            if (row['title'] is String) row['title'],
        };
        final related = rows(data['relations']);
        final genres = [...rows(data['genres']), ...rows(data['themes'])];
        final tabs = [
          'Details',
          if (anime) 'Episodes',
          if (related.isNotEmpty) 'Related',
          'Characters',
          'Stats',
          'Reviews',
          'Titles',
        ];
        Future<void> copy(String text) async {
          await Clipboard.setData(ClipboardData(text: text));
          if (context.mounted) _toast(context, 'Title copied');
        }

        return DefaultTabController(
          animationDuration: context.thadamColors.minimal
              ? Duration.zero
              : kTabScrollDuration,
          length: tabs.length,
          child: Column(
            children: [
              Expanded(
                child: NestedScrollView(
                  headerSliverBuilder: (context, scrolled) => [
                    SliverAppBar(
                      pinned: true,
                      expandedHeight: 180,
                      backgroundColor: colors.background,
                      surfaceTintColor: Colors.transparent,
                      foregroundColor: scrolled ? colors.text : Colors.white,
                      actions: [
                        IconButton(
                          tooltip: 'Share',
                          icon: const Icon(LucideIcons.share_2),
                          onPressed: () => SharePlus.instance.share(
                            ShareParams(
                              text: 'https://myanimelist.net/$kind/${item.id}',
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Open MyAnimeList',
                          icon: const Icon(LucideIcons.external_link),
                          onPressed: () => launchUrl(
                            Uri.https('myanimelist.net', '/$kind/${item.id}'),
                          ),
                        ),
                      ],
                      flexibleSpace: FlexibleSpaceBar(
                        background: Stack(
                          fit: StackFit.expand,
                          children: [
                            ThadamMediaImage(
                              imageUrl: item.coverImage,
                              isAdult: item.isAdult,
                              fit: BoxFit.cover,
                              errorWidget: (_, _, _) => const SizedBox.shrink(),
                            ),
                            DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Colors.black54,
                                    Colors.black26,
                                    colors.background,
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                detailCover(
                                  colors,
                                  item.coverImage,
                                  adult: item.isAdult,
                                  anime: anime,
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      GestureDetector(
                                        onTap: () => copy(item.title),
                                        onLongPress: () => copy(item.title),
                                        child: Text(
                                          item.title,
                                          style: AppTypography.display(
                                            color: colors.text,
                                            fontSize: 21,
                                          ),
                                        ),
                                      ),
                                      if (titles.length > 1) ...[
                                        const SizedBox(height: 6),
                                        Text(
                                          titles.elementAt(1),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTypography.sans(
                                            color: colors.textMuted,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ],
                                      const SizedBox(height: 10),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 6,
                                        children: [
                                          if (data['score'] != null)
                                            detailBadge(
                                              colors,
                                              data['score'].toString(),
                                              colors.star,
                                              LucideIcons.star,
                                            ),
                                          if (item.format != null)
                                            detailBadge(
                                              colors,
                                              item.format!,
                                              colors.accent,
                                              anime
                                                  ? LucideIcons.tv
                                                  : LucideIcons.book_open,
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        [
                                          item.status,
                                          if (item.episodes != null)
                                            '${item.episodes} episodes',
                                          if (item.chapters != null)
                                            '${item.chapters} chapters',
                                        ].whereType<String>().join(' · '),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  body: Column(
                    children: [
                      detailTabBar(colors, tabs),
                      Expanded(
                        child: TabBarView(
                          children: [
                            ListView(
                              padding: _padding,
                              children: [
                                if (genres.isNotEmpty)
                                  if (colors.minimal)
                                    detailGenres(colors, [
                                      for (final g in genres)
                                        ((g['name'] ?? '').toString(), null),
                                    ])
                                  else Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: [
                                      for (final g in genres)
                                        ThadamOutlineChip(
                                          label: g['name'],
                                          compact: true,
                                        ),
                                    ],
                                  ),
                                _heading(context, 'Synopsis'),
                                SelectableText(
                                  data['synopsis'] ?? 'No synopsis available.',
                                ),
                                _heading(context, 'Information'),
                                entryPanel(
                                  context,
                                  Column(
                                    children: [
                                      for (final pair in <String, dynamic>{
                                        'Format': item.format,
                                        'Status': item.status,
                                        if (anime) 'Episodes': item.episodes,
                                        if (!anime) 'Chapters': item.chapters,
                                        if (!anime) 'Volumes': data['volumes'],
                                        anime ? 'Aired' : 'Published':
                                            data[anime
                                                ? 'aired'
                                                : 'published']?['string'],
                                        'Season': data['season'] == null
                                            ? null
                                            : "${_label(data['season'])} ${data['year'] ?? ''}",
                                        'Broadcast':
                                            data['broadcast']?['string'],
                                        'Duration': data['duration'],
                                        'Source': data['source'],
                                        'Rating': data['rating'],
                                      }.entries)
                                        if (pair.value != null)
                                          _fact(
                                            context,
                                            pair.key,
                                            pair.value.toString(),
                                          ),
                                    ],
                                  ),
                                ),
                                for (final key in [
                                  'studios',
                                  'authors',
                                  'producers',
                                  'serializations',
                                  'demographics',
                                ])
                                  if (rows(data[key]).isNotEmpty) ...[
                                    _heading(
                                      context,
                                      key[0].toUpperCase() + key.substring(1),
                                    ),
                                    Text(
                                      rows(
                                        data[key],
                                      ).map((e) => e['name']).join(', '),
                                    ),
                                  ],
                                if (data['background'] != null) ...[
                                  _heading(context, 'Background'),
                                  Text(data['background']),
                                ],
                                for (final link in rows(data['streaming']))
                                  ListTile(
                                    title: Text(link['name']),
                                    trailing: const Icon(
                                      LucideIcons.external_link,
                                    ),
                                    onTap: () {
                                      final url = Uri.tryParse(
                                        link['url'] ?? '',
                                      );
                                      if (url?.scheme == 'https') {
                                        launchUrl(url!);
                                      }
                                    },
                                  ),
                              ],
                            ),
                            if (anime)
                              _DetailFeed(
                                'anime/${item.id}/episodes',
                                episodes: true,
                              ),
                            if (related.isNotEmpty)
                              ListView(
                                padding: _padding,
                                children: [
                                  for (final group in related)
                                    for (final r in rows(group['entry']))
                                      if ([
                                            'anime',
                                            'manga',
                                          ].contains(r['type']) &&
                                          r['mal_id'] is int)
                                        ListTile(
                                          title: Text(r['name']),
                                          subtitle: Text(group['relation']),
                                          trailing: const Icon(
                                            LucideIcons.chevron_right,
                                          ),
                                          onTap: () => _details(
                                            context,
                                            MediaItem(
                                              id: r['mal_id'],
                                              title: r['name'],
                                              type: r['type']
                                                  .toString()
                                                  .toUpperCase(),
                                              coverImage: '',
                                            ),
                                          ),
                                        ),
                                ],
                              ),
                            _Load(
                              () => catalog.get('$kind/${item.id}/characters'),
                              (result, _) {
                                final cast = rows(result['data']);
                                if (cast.isEmpty) {
                                  return const Center(
                                    child: Text('No characters found.'),
                                  );
                                }
                                return ListView.builder(
                                  padding: _padding,
                                  itemCount: cast.length,
                                  itemBuilder: (context, i) {
                                    final c = object(cast[i]['character']);
                                    return ListTile(
                                      leading: ThadamMediaImage(
                                        imageUrl:
                                            c['images']?['jpg']?['image_url'] ??
                                            '',
                                        isAdult: item.isAdult,
                                        width: 38,
                                        height: 52,
                                        fit: BoxFit.cover,
                                        errorWidget: (_, _, _) =>
                                            const Icon(LucideIcons.user),
                                      ),
                                      title: Text(c['name'] ?? ''),
                                      subtitle: Text(cast[i]['role'] ?? ''),
                                    );
                                  },
                                );
                              },
                            ),
                            _stats(context, kind, item.id, data),
                            _DetailFeed('$kind/${item.id}/reviews'),
                            ListView(
                              padding: _padding,
                              children: [
                                for (final title in titles)
                                  ListTile(
                                    trailing: const Icon(
                                      LucideIcons.copy,
                                      size: 18,
                                    ),
                                    title: Text(title),
                                    onTap: () => copy(title),
                                    onLongPress: () => copy(title),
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
              SafeArea(
                top: false,
                minimum: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: SizedBox(
                  width: double.infinity,
                  child: ListenableBuilder(
                    listenable: Listenable.merge([
                      malClient,
                      malClient.changes,
                    ]),
                    builder: (context, _) {
                      if (!malClient.connected) return _connect(context);
                      return _Load<Json>(
                        () async => {
                          'entry': await malClient.entry(kind, item.id),
                        },
                        (response, _) {
                          final entry = response['entry'] as Json?;
                          return FilledButton.icon(
                            icon: Icon(
                              entry == null
                                  ? LucideIcons.plus
                                  : LucideIcons.pencil,
                            ),
                            label: Text(
                              entry == null
                                  ? 'Add to My List'
                                  : "${_states(anime)[_status(entry, anime)]} / ${anime ? 'EP' : 'CH'} ${_progress(entry, anime)}",
                            ),
                            onPressed: () => _edit(
                              context,
                              item,
                              entry,
                              totalVolumes: data['volumes'],
                            ),
                          );
                        },
                        key: ValueKey((
                          malClient.generation,
                          malClient.changes.value,
                        )),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}

Future<void> _edit(
  BuildContext context,
  MediaItem item,
  Json? entry, {
  int? totalVolumes,
}) async {
  final updated = await showModalBottomSheet<int>(
    context: context,
    sheetAnimationStyle: context.thadamAnimationStyle,
    isScrollControlled: true,
    useSafeArea: true,
    enableDrag: false,
    backgroundColor: Colors.transparent,
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * .94,
    ),
    builder: (_) => _Editor(item, entry, totalVolumes),
  );
  if (context.mounted && updated != null) {
    _toast(
      context,
      "${item.title} · ${item.type == 'ANIME' ? 'Episode' : 'Chapter'} $updated updated",
    );
  }
}

class _Editor extends StatefulWidget {
  const _Editor(this.item, this.entry, this.totalVolumes);
  final MediaItem item;
  final Json? entry;
  final int? totalVolumes;
  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  bool get anime => widget.item.type == 'ANIME';
  late final original = widget.entry ?? <String, dynamic>{};
  late String status = _status(original, anime);
  late int progress = _progress(original, anime);
  String? beforeCompletion;
  @override
  void initState() {
    super.initState();
    // Offer a correction on Save for entries already at the last episode/chapter.
    final total = anime ? widget.item.episodes : widget.item.chapters;
    if (total != null &&
        total > 0 &&
        progress >= total &&
        (status == 'CURRENT' || status == 'REPEATING')) {
      beforeCompletion = status;
      status = 'COMPLETED';
    }
  }

  void changeProgress(num value) {
    final total = anime ? widget.item.episodes : widget.item.chapters;
    setState(() {
      progress = value.toInt();
      if (total == null || total <= 0) return;
      if (progress >= total && status != 'COMPLETED') {
        beforeCompletion = status;
        status = 'COMPLETED';
      } else if (progress < total && beforeCompletion != null) {
        status = beforeCompletion!;
        beforeCompletion = null;
      }
    });
  }

  late int volumes = original['num_volumes_read'] ?? 0;
  late int score = original['score'] ?? 0;
  late int repeats =
      original[anime ? 'num_times_rewatched' : 'num_times_reread'] ?? 0;
  late final notes = TextEditingController(text: original['comments']);
  bool busy = false;
  String? error;
  @override
  void dispose() {
    notes.dispose();
    super.dispose();
  }

  Future<void> save({bool remove = false}) async {
    if (busy) return;
    if (remove) {
      final ok = await showDialog<bool>(
        context: context,
        animationStyle: context.thadamAnimationStyle,
        builder: (ctx) => AlertDialog(
          title: const Text('Remove from MyAnimeList?'),
          content: Text(widget.item.title),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Remove'),
            ),
          ],
        ),
      );
      if (!mounted || ok != true) return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final changed = progress != _progress(original, anime);
      final repeatKey = anime ? 'num_times_rewatched' : 'num_times_reread';
      final flag = anime ? 'is_rewatching' : 'is_rereading';
      final fields = {
        if (widget.entry == null || status != _status(original, anime)) ...{
          'status': _remoteStatus(status, anime),
          flag: status == 'REPEATING' ? 'true' : 'false',
        },
        if (changed) _progressField(anime): '$progress',
        if (!anime && volumes != (original['num_volumes_read'] ?? 0))
          'num_volumes_read': '$volumes',
        if (score != (original['score'] ?? 0)) 'score': '$score',
        if (repeats != (original[repeatKey] ?? 0)) repeatKey: '$repeats',
        if (notes.text != (original['comments'] ?? '')) 'comments': notes.text,
      };
      if (remove || fields.isNotEmpty) {
        final saved = await malClient.save(
          _kind(anime),
          widget.item.id,
          remove ? null : fields,
        );
        if (mounted &&
            !remove &&
            _status(original, anime) != 'COMPLETED' &&
            saved?['status'] == 'completed') {
          showThadamConfetti(context);
        }
      }
      if (mounted) {
        Navigator.pop<int>(context, !remove && changed ? progress : null);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          error = problem(e);
          busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final colors = context.thadamColors;
    final total = anime ? item.episodes : item.chapters;
    final tint = colors.forStatus(status);
    return EntryEditorSheet(
      title: item.title,
      coverUrl: item.coverImage,
      isAdult: item.isAdult,
      total: total,
      media: anime ? 'Anime' : 'Manga',
      isAnime: anime,
      editing: widget.entry != null,
      saving: busy,
      onSave: save,
      onDelete: widget.entry == null ? null : () => save(remove: true),
      error: error,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
        children: [
          _heading(context, 'Status'),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns =
                  constraints.maxWidth >= 300 &&
                      MediaQuery.textScalerOf(context).scale(14) <= 18
                  ? 2
                  : 1;
              return Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  for (final e in _states(anime).entries)
                    SizedBox(
                      width:
                          (constraints.maxWidth - 10 * (columns - 1)) / columns,
                      child: entryStatusButton(
                        colors,
                        e.value,
                        switch (e.key) {
                          'COMPLETED' => LucideIcons.circle_check,
                          'PLANNING' => LucideIcons.clock,
                          'PAUSED' => LucideIcons.pause,
                          'REPEATING' => LucideIcons.repeat_2,
                          'DROPPED' => LucideIcons.x,
                          _ => LucideIcons.play,
                        },
                        colors.forStatus(e.key),
                        status == e.key,
                        () => setState(() {
                          beforeCompletion = null;
                          status = e.key;
                          if (status == 'COMPLETED' &&
                              total != null &&
                              total > 0) {
                            progress = total;
                          }
                        }),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          _heading(context, anime ? 'Episodes watched' : 'Chapters read'),
          entryProgress(
            context,
            progress,
            total,
            changeProgress,
            tint,
            onMax: total == null || total <= 0
                ? null
                : () => changeProgress(total),
          ),
          if (!anime) ...[
            _heading(context, 'Volumes read'),
            entryProgress(
              context,
              volumes,
              widget.totalVolumes,
              (v) => setState(() => volumes = v.toInt()),
              tint,
            ),
          ],
          _heading(context, 'Your rating'),
          entryRatingPanel(
            context,
            Column(
              children: [
                Row(
                  children: [
                    Icon(LucideIcons.star, color: colors.star, size: 18),
                    const SizedBox(width: 8),
                    Text(score == 0 ? 'Unrated' : '$score / 10'),
                    const Spacer(),
                    TextButton(
                      onPressed: () => setState(() => score = 0),
                      child: const Text('Clear'),
                    ),
                  ],
                ),
                Slider(
                  value: score.toDouble(),
                  max: 10,
                  divisions: 10,
                  activeColor: colors.accent,
                  onChanged: (v) => setState(() => score = v.round()),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (colors.minimal) Divider(color: colors.border, height: 24),
          ExpansionTile(
            expansionAnimationStyle: context.thadamAnimationStyle,
            tilePadding: EdgeInsets.zero,
            title: Text(
              'Details & history',
              style: AppTypography.display(color: colors.text, fontSize: 17),
            ),
            children: [
              _heading(context, anime ? 'Rewatches' : 'Rereads'),
              entryProgress(
                context,
                repeats,
                null,
                (v) => setState(() => repeats = v.toInt()),
                tint,
              ),
            ],
          ),
          _heading(context, 'Personal notes'),
          TextField(
            controller: notes,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(
              hintText: 'Write your thoughts about this series',
            ),
          ),
        ],
      ),
    );
  }
}

Widget _fact(BuildContext context, String label, String value) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 5),
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        flex: 2,
        child: Text(
          label,
          style: AppTypography.sans(
            color: context.thadamColors.textMuted,
            fontSize: 13,
          ),
        ),
      ),
      const SizedBox(width: 8),
      Expanded(flex: 3, child: Text(value, textAlign: TextAlign.end)),
    ],
  ),
);

Widget _stats(BuildContext context, String kind, int id, Json data) {
  final colors = context.thadamColors;
  final number = MaterialLocalizations.of(context).formatDecimal;
  final anime = kind == 'anime';
  final score = data['score'] as num?;
  return ListView(
    key: PageStorageKey('mal-stats-$kind-$id'),
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
    children: [
      ThadamEntrance(
        child: statCards([
          if (score != null)
            statCard(
              colors,
              LucideIcons.star,
              score.toStringAsFixed(2),
              'Average score',
              iconColor: colors.star,
            ),
          if (data['members'] is int)
            statCard(
              colors,
              LucideIcons.trending_up,
              number(data['members']),
              'Members',
            ),
          if (data['favorites'] is int)
            statCard(
              colors,
              LucideIcons.heart,
              number(data['favorites']),
              'Favorites',
              iconColor: colors.error,
            ),
        ]),
      ),
      const SizedBox(height: 24),
      _Load(() => catalog.get('$kind/$id/statistics'), (result, _) {
        final stats = object(result['data']);
        final votes = <int, int>{};
        for (final row in rows(stats['scores'])) {
          final rating = row['score'], count = row['votes'];
          if (rating is int && rating >= 1 && rating <= 10 && count is int) {
            votes[rating] = count;
          }
        }
        final counts = <String, int>{};
        for (final key in [
          anime ? 'watching' : 'reading',
          'completed',
          'on_hold',
          'dropped',
          anime ? 'plan_to_watch' : 'plan_to_read',
        ]) {
          final count = stats[key];
          if (count is int) counts[_status({'status': key}, anime)] = count;
        }
        if (votes.isEmpty && counts.isEmpty) {
          return const Center(child: Text('No stats available'));
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (votes.isNotEmpty) ...[
              ThadamEntrance(index: 1, child: _ratingChart(colors, votes)),
              const SizedBox(height: 24),
            ],
            if (counts.isNotEmpty)
              ThadamEntrance(
                index: 2,
                child: _statusChart(context, anime, counts),
              ),
            if (stats['total'] is int)
              _fact(context, 'Total list entries', number(stats['total'])),
          ],
        );
      }),
      if (data['rank'] is int ||
          data['popularity'] is int ||
          data['scored_by'] is int) ...[
        const SizedBox(height: 12),
        ThadamEntrance(
          index: 3,
          child: statCards([
            if (data['rank'] is int)
              statCard(
                colors,
                LucideIcons.trophy,
                "#${number(data['rank'])}",
                'Score rank',
                iconColor: colors.star,
              ),
            if (data['popularity'] is int)
              statCard(
                colors,
                LucideIcons.trending_up,
                "#${number(data['popularity'])}",
                'Popularity',
              ),
            if (data['scored_by'] is int)
              statCard(
                colors,
                LucideIcons.users,
                number(data['scored_by']),
                'Ratings',
              ),
          ]),
        ),
      ],
    ],
  );
}

class _DetailFeed extends StatefulWidget {
  const _DetailFeed(this.path, {this.episodes = false});
  final String path;
  final bool episodes;
  @override
  State<_DetailFeed> createState() => _DetailFeedState();
}

class _DetailFeedState extends State<_DetailFeed> {
  final entries = <Json>[];
  int page = 1;
  bool more = true, busy = false;
  Object? error;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final response = await catalog.get(widget.path, query: {'page': '$page'});
      if (!mounted) return;
      final items = rows(response['data']);
      entries.addAll(items);
      more =
          items.isNotEmpty && response['pagination']?['has_next_page'] == true;
      page++;
    } catch (e) {
      error = e;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    return ListView.separated(
      padding: _padding,
      itemCount: entries.length + 1,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        if (index == entries.length) {
          return Center(
            child: busy
                ? const ThadamSpinner()
                : error != null
                ? _retry(error, load)
                : more
                ? OutlinedButton(
                    onPressed: load,
                    child: const Text('Load more'),
                  )
                : entries.isEmpty
                ? Text(
                    widget.episodes
                        ? 'No episodes available'
                        : 'No reviews available',
                  )
                : const SizedBox.shrink(),
          );
        }
        final row = entries[index];
        final episode = widget.episodes;
        final title = episode
            ? (row['title'] ?? 'Episode ${row['mal_id']}')
            : (row['user']?['username'] ?? 'MyAnimeList reviewer');
        final body = episode ? row['synopsis'] : row['review'];
        final date = DateTime.tryParse(row[episode ? 'aired' : 'date'] ?? '');
        final subtitle = [
          if (date != null)
            MaterialLocalizations.of(context).formatMediumDate(date),
          if (row['score'] != null) "★ ${row['score']}",
          if (row['filler'] == true) 'Filler',
          if (row['recap'] == true) 'Recap',
          if (row['is_spoiler'] == true) 'Spoilers',
        ].join(' · ');
        final leading = episode
            ? Text(
                "#${row['mal_id']}",
                style: AppTypography.display(
                  color: colors.accent,
                  fontSize: 14,
                ),
              )
            : Icon(LucideIcons.user, color: colors.textMuted);
        return entryPanel(
          context,
          body is! String || body.isEmpty
              ? ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: leading,
                  title: Text(title),
                  subtitle: Text(subtitle),
                )
              : ExpansionTile(
                  key: PageStorageKey((widget.path, index)),
                  shape: const Border(),
                  tilePadding: EdgeInsets.zero,
                  leading: leading,
                  title: Text(title),
                  subtitle: Text(subtitle),
                  children: [SelectableText(body)],
                ),
        );
      },
    );
  }
}
