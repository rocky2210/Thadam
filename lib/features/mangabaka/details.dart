part of 'shell.dart';

void _link(String? value) {
  final uri = Uri.tryParse(value ?? '');
  if (uri != null && uri.scheme == 'https' && uri.host.isNotEmpty) {
    launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

Widget _markdown(String value) => MarkdownBody(
  data: value,
  onTapLink: (_, url, _) => _link(url),
  imageBuilder: (_, _, alt) => Text(alt ?? ''),
);

Future<void> _copyTitle(BuildContext context, String title) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await Clipboard.setData(ClipboardData(text: title));
  } catch (_) {
    if (context.mounted) {
      messenger.showSnackBar(
        ThadamSnackBar(content: const Text('Could not copy title')),
      );
    }
    return;
  }
  if (context.mounted) {
    messenger.showSnackBar(ThadamSnackBar(content: const Text('Title copied')));
  }
}

Widget _titleText(
  BuildContext context,
  String title, {
  TextStyle? style,
  int? maxLines,
}) {
  void copy() => _copyTitle(context, title);
  return Semantics(
    button: true,
    hint: 'Copy title',
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: copy,
      onLongPress: copy,
      child: Text(
        title,
        style: style,
        maxLines: maxLines,
        overflow: maxLines == null ? null : TextOverflow.ellipsis,
      ),
    ),
  );
}

class _Details extends StatelessWidget {
  final Json preview;
  const _Details(this.preview);
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: mangaBaka,
    builder: (context, _) => _page(context),
  );
  Widget _page(BuildContext context) {
    final id = preview['id'] as int;
    return Scaffold(
      backgroundColor: context.thadamColors.background,
      body: _Load(() => mangaBaka.data('/v2/series/$id', query: {'schema': 'full'}), (
        series,
        refresh,
      ) {
        if (!_allowed(series)) {
          return const Center(child: Text('Hidden by content settings'));
        }
        final tags = rows(
          series['tags'],
        ).where((t) => t['is_spoiler'] != true && _allowed(t));
        final published = object(series['published']);
        final genres = tags.where((tag) => tag['is_genre'] == true);
        final themes = tags.where((tag) => tag['is_genre'] != true);
        final publishers = rows(series['publishers']);
        String? date(String field) {
          final value = published[field] as String?;
          if (value == null) return null;
          return published['${field}_is_estimated'] == true
              ? value.split('-').first
              : value;
        }

        final facts = {
          'Authors': (series['authors'] as List?)?.join(', '),
          'Artists': (series['artists'] as List?)?.join(', '),
          'Chapters': series['total_chapters'],
          'Volumes': series['final_volume'],
          'Started': date('start_date'),
          'Ended': date('end_date'),
          'Language': series['original_language'],
          'Content rating': series['content_rating'],
          if (series['is_licensed'] != null)
            'Licensed': series['is_licensed'] == true ? 'Yes' : 'No',
        };
        final relations = rows(series['relationships']);
        final links = rows(series['links']);
        final colors = context.thadamColors;
        final item = _item(series);
        final feeds = {
          for (final section in _SeriesSection.values)
            if (section != _SeriesSection.activity || mangaBaka.connected)
              section.label: section,
        };
        final labels = [
          'Details',
          if (mangaBaka.connected) 'Activity',
          'Stats',
          if (relations.isNotEmpty) 'Related',
          'Similar',
          'Stacks',
          'News',
          if (rows(series['titles']).isNotEmpty) 'Titles',
          if (links.isNotEmpty) 'Links',
        ];
        final native = rows(series['titles'])
            .where((t) => t['language'] == series['original_language'])
            .firstOrNull?['title'];
        return DefaultTabController(
          key: ValueKey((id, mangaBaka.generation)),
          animationDuration: colors.minimal
              ? Duration.zero
              : kTabScrollDuration,
          length: labels.length,
          child: Scaffold(
            backgroundColor: colors.background,
            bottomNavigationBar: Material(
              color: colors.surface,
              child: SafeArea(
                top: false,
                minimum: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: SizedBox(
                  height: 46,
                  child: ListenableBuilder(
                    listenable: Listenable.merge([
                      mangaBaka,
                      mangaBaka.revision,
                    ]),
                    builder: (context, _) {
                      if (!mangaBaka.connected) return _connect(context);
                      return _Load(
                        key: ValueKey((
                          mangaBaka.generation,
                          mangaBaka.revision.value,
                        )),
                        () async => (entry: await mangaBaka.entry(id)),
                        (result, reload) {
                          final entry = result.entry;
                          return FilledButton.icon(
                            icon: Icon(
                              entry == null
                                  ? LucideIcons.bookmark_plus
                                  : entry['state'] == 'completed'
                                  ? LucideIcons.circle_check
                                  : LucideIcons.pencil,
                              size: 17,
                            ),
                            label: Text(
                              entry == null
                                  ? 'Add to list'
                                  : "${_states[entry['state']]}  /  CH ${entry['progress_chapter'] ?? 0}",
                            ),
                            onPressed: () => _edit(context, series, entry),
                          );
                        },
                      );
                    },
                  ),
                ),
              ),
            ),
            body: ThadamRefreshIndicator(
              onRefresh: refresh,
              child: NestedScrollView(
                headerSliverBuilder: (context, scrolled) => [
                  SliverAppBar(
                    expandedHeight: 180,
                    pinned: true,
                    backgroundColor: colors.background,
                    title: Builder(
                      builder: (context) {
                        final extent = context
                            .dependOnInheritedWidgetOfExactType<
                              FlexibleSpaceBarSettings
                            >();
                        if (extent != null &&
                            extent.currentExtent > extent.minExtent + 8) {
                          return const SizedBox.shrink();
                        }
                        return _titleText(context, item.title, maxLines: 1);
                      },
                    ),
                    actions: [
                      if (series['canonical_url'] != null)
                        IconButton(
                          tooltip: 'Open MangaBaka',
                          icon: const Icon(LucideIcons.external_link),
                          onPressed: () => _link(series['canonical_url']),
                        ),
                    ],
                    flexibleSpace: detailBanner(
                      colors,
                      item.coverImage,
                      adult: item.isAdult,
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          detailCover(
                            colors,
                            item.coverImage,
                            adult: item.isAdult,
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _titleText(
                                  context,
                                  item.title,
                                  style: AppTypography.display(
                                    color: colors.text,
                                    fontSize: 21,
                                  ),
                                ),
                                if (native != null && native != item.title)
                                  _titleText(
                                    context,
                                    native,
                                    maxLines: 2,
                                    style: AppTypography.sans(
                                      color: colors.textMuted,
                                      fontSize: 13,
                                    ),
                                  ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    if (item.averageScore != null)
                                      detailBadge(
                                        colors,
                                        (item.averageScore! / 10)
                                            .toStringAsFixed(1),
                                        colors.star,
                                        LucideIcons.star,
                                      ),
                                    if (item.status != null)
                                      detailBadge(
                                        colors,
                                        item.status!,
                                        series['status'] == 'releasing'
                                            ? colors.success
                                            : colors.textMuted,
                                        series['status'] == 'completed'
                                            ? LucideIcons.circle_check
                                            : LucideIcons.circle,
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  [
                                    ?item.format,
                                    if (series['total_chapters'] != null)
                                      "${series['total_chapters']} ch",
                                    if (series['final_volume'] != null)
                                      "${series['final_volume']} vol",
                                  ].join(' · '),
                                  style: AppTypography.sans(
                                    color: colors.textMuted,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SliverOverlapAbsorber(
                    handle: NestedScrollView.sliverOverlapAbsorberHandleFor(
                      context,
                    ),
                    sliver: SliverPersistentHeader(
                      pinned: true,
                      delegate: detailTabs(colors, labels),
                    ),
                  ),
                ],
                body: TabBarView(
                  children: [
                    for (final label in labels)
                      Builder(
                        builder: (context) => CustomScrollView(
                          key: PageStorageKey(label),
                          slivers: [
                            SliverOverlapInjector(
                              handle:
                                  NestedScrollView.sliverOverlapAbsorberHandleFor(
                                    context,
                                  ),
                            ),
                            SliverPadding(
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                              sliver: feeds.containsKey(label)
                                  ? label == 'Activity'
                                        ? ValueListenableBuilder(
                                            valueListenable: mangaBaka.revision,
                                            builder: (context, revision, _) =>
                                                _SeriesFeed(
                                                  id,
                                                  _SeriesSection.activity,
                                                  key: ValueKey((
                                                    series,
                                                    revision,
                                                  )),
                                                ),
                                          )
                                        : _SeriesFeed(
                                            id,
                                            feeds[label]!,
                                            relations: relations,
                                            key: ValueKey((series, label)),
                                          )
                                  : SliverList.list(
                                      children: [
                                        if (label == 'Details') ...[
                                          if (genres.isNotEmpty)
                                            Padding(
                                              padding: const EdgeInsets.only(
                                                top: 14,
                                              ),
                                              child: colors.minimal
                                                  ? detailGenres(colors, [
                                                      for (final genre
                                                          in genres)
                                                        (
                                                          (genre['name'] ?? '')
                                                              .toString(),
                                                          null,
                                                        ),
                                                    ])
                                                  : Wrap(
                                                      spacing: 6,
                                                      runSpacing: 6,
                                                      children: [
                                                        for (final genre
                                                            in genres)
                                                          ThadamOutlineChip(
                                                            label:
                                                                genre['name'],
                                                            compact: true,
                                                            tint: colors.accent,
                                                          ),
                                                      ],
                                                    ),
                                            ),
                                          if (series['description'] !=
                                              null) ...[
                                            _heading(context, 'Synopsis'),
                                            _markdown(series['description']),
                                          ],
                                          _heading(context, 'Information'),
                                          for (final fact in facts.entries)
                                            if (fact.value != null &&
                                                fact.value != '')
                                              Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      vertical: 5,
                                                    ),
                                                child: Row(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    SizedBox(
                                                      width: 125,
                                                      child: Text(
                                                        fact.key,
                                                        style: TextStyle(
                                                          color: context
                                                              .thadamColors
                                                              .textMuted,
                                                        ),
                                                      ),
                                                    ),
                                                    Expanded(
                                                      child: Text(
                                                        fact.value.toString(),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                          if (publishers.isNotEmpty) ...[
                                            _heading(context, 'Publishers'),
                                            for (final publisher in publishers)
                                              ListTile(
                                                contentPadding: EdgeInsets.zero,
                                                dense: true,
                                                title: Text(
                                                  publisher['name'] ??
                                                      'Unknown publisher',
                                                ),
                                                subtitle:
                                                    publisher['language'] ==
                                                        null
                                                    ? null
                                                    : Text(
                                                        publisher['language'],
                                                      ),
                                                trailing:
                                                    publisher['canonical_url'] ==
                                                        null
                                                    ? null
                                                    : const Icon(
                                                        LucideIcons
                                                            .external_link,
                                                        size: 16,
                                                      ),
                                                onTap:
                                                    publisher['canonical_url'] ==
                                                        null
                                                    ? null
                                                    : () => _link(
                                                        publisher['canonical_url'],
                                                      ),
                                              ),
                                          ],
                                          if (themes.isNotEmpty) ...[
                                            _heading(context, 'Tags'),
                                            Wrap(
                                              spacing: 6,
                                              runSpacing: 6,
                                              children: [
                                                for (final tag in themes)
                                                  ThadamOutlineChip(
                                                    label: tag['name'],
                                                    compact: true,
                                                  ),
                                              ],
                                            ),
                                          ],
                                        ],
                                        if (label == 'Stats')
                                          _SeriesStats(series),
                                        if (label == 'Titles')
                                          for (final title in rows(
                                            series['titles'],
                                          ))
                                            ListTile(
                                              contentPadding: EdgeInsets.zero,
                                              title: Text(title['title']),
                                              onTap: () => _copyTitle(
                                                context,
                                                title['title'],
                                              ),
                                              onLongPress: () => _copyTitle(
                                                context,
                                                title['title'],
                                              ),
                                              subtitle: Text(
                                                [
                                                  title['language'],
                                                  ...(title['traits']
                                                          as List? ??
                                                      const []),
                                                ].join(' · '),
                                              ),
                                            ),
                                        if (label == 'Links')
                                          for (final link in links)
                                            ListTile(
                                              contentPadding: EdgeInsets.zero,
                                              title: Text(
                                                link['name_display'] ??
                                                    link['name'] ??
                                                    link['url'],
                                              ),
                                              trailing: const Icon(
                                                LucideIcons.external_link,
                                              ),
                                              onTap: () => _link(link['url']),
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
            ),
          ),
        );
      }),
    );
  }
}

class _SeriesStats extends StatelessWidget {
  const _SeriesStats(this.series);
  final Json series;
  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    final rating = series['rating'] as num?;
    final popularity = object(series['popularity']);
    final global = object(popularity['global']);
    final byType = object(popularity['type']);
    final source = object(series['source']);
    const names = {
      'anilist': 'AniList',
      'anime_planet': 'Anime-Planet',
      'anime_news_network': 'Anime News Network',
      'kitsu': 'Kitsu',
      'manga_updates': 'MangaUpdates',
      'my_anime_list': 'MyAnimeList',
      'shikimori': 'Shikimori',
    };
    final scores = <String, num>{
      for (final entry in source.entries)
        if (object(entry.value)['rating_normalized'] case final num score)
          names[entry.key] ?? entry.key: score,
    };
    const periods = {
      '1d': 'Yesterday',
      '1w': '1 week ago',
      '1mo': '1 month ago',
      '3mo': '3 months ago',
      '6mo': '6 months ago',
      '1y': '1 year ago',
    };
    final history = object(global['history']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        Row(
          spacing: 10,
          children: [
            Expanded(
              child: ProfileStatCard(
                label: 'RATING / 100',
                value: rating?.toStringAsFixed(1) ?? '—',
                icon: LucideIcons.star,
              ),
            ),
            Expanded(
              child: ProfileStatCard(
                label: 'RATINGS',
                value: series['rating_count']?.toString() ?? '—',
                icon: LucideIcons.users,
              ),
            ),
          ],
        ),
        if (global['current'] != null || byType['current'] != null) ...[
          _heading(context, 'Popularity'),
          entryPanel(
            context,
            Column(
              children: [
                for (final rank in {
                  'Overall': global['current'],
                  _formats[series['type']] ?? 'Format': byType['current'],
                }.entries)
                  if (rank.value != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          Expanded(child: Text(rank.key)),
                          Text(
                            '#${rank.value}',
                            style: AppTypography.display(
                              color: colors.accent,
                              fontSize: 16,
                            ),
                          ),
                        ],
                      ),
                    ),
              ],
            ),
          ),
        ],
        if (scores.isNotEmpty) ...[
          _heading(context, 'Source ratings'),
          for (final entry in scores.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(entry.key)),
                      Text('${entry.value.toStringAsFixed(1)} / 100'),
                    ],
                  ),
                  const SizedBox(height: 6),
                  LinearProgressIndicator(
                    value: (entry.value / 100).clamp(0.0, 1.0),
                    minHeight: 5,
                    borderRadius: BorderRadius.circular(6),
                    color: colors.accent,
                    backgroundColor: colors.surfaceRaised,
                  ),
                ],
              ),
            ),
        ],
        if (history.values.any((v) => v != null)) ...[
          _heading(context, 'Global rank history'),
          for (final period in periods.entries)
            if (history[period.key] != null)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(period.value),
                trailing: Text('#${history[period.key]}'),
              ),
        ],
      ],
    );
  }
}
