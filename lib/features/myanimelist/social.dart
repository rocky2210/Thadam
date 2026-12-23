part of 'shell.dart';

class _Statistics extends StatelessWidget {
  const _Statistics(this.anime, this.manga, this.user);
  final List<Json> anime, manga;
  final Json user;
  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    return DefaultTabController(
      animationDuration: context.thadamColors.minimal
          ? Duration.zero
          : kTabScrollDuration,
      length: 2,
      child: Scaffold(
        backgroundColor: colors.background,
        appBar: _bar(context, 'Statistics'),
        body: Column(
          children: [
            detailTabBar(colors, ['Anime', 'Manga']),
            Expanded(
              child: TabBarView(
                children: [breakdown(context, true), breakdown(context, false)],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget breakdown(BuildContext context, bool isAnime) {
    final colors = context.thadamColors;
    final number = MaterialLocalizations.of(context).formatDecimal;
    final statuses = {for (final key in _states(isAnime).keys) key: 0};
    final scores = {for (int i = 10; i >= 0; i--) i: 0};
    final formats = <String, int>{};
    int total = 0, progress = 0, volumes = 0;
    for (final row in isAnime ? anime : manga) {
      final item = _item(row['node'], isAnime);
      if (!SettingsManager().allowsMedia(item.isAdult)) continue;
      final entry = object(row['list_status']);
      final state = _status(entry, isAnime);
      statuses[state] = statuses[state]! + 1;
      final rating = entry['score'] as int? ?? 0;
      scores[rating] = (scores[rating] ?? 0) + 1;
      final format = _label(item.format ?? 'Unknown');
      formats[format] = (formats[format] ?? 0) + 1;
      total++;
      progress += _progress(entry, isAnime);
      volumes += entry['num_volumes_read'] as int? ?? 0;
    }

    final rated = total - scores[0]!;
    final sum = scores.entries.fold<int>(0, (sum, e) => sum + e.key * e.value);
    final days = user['anime_statistics']?['num_days_watched'] as num?;
    final sortedFormats = formats.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return ListView(
      key: PageStorageKey(isAnime ? 'anime-stats' : 'manga-stats'),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        ThadamEntrance(
          child: statCards([
            statCard(
              colors,
              isAnime ? LucideIcons.film : LucideIcons.book_open,
              number(total),
              'Titles',
            ),
            statCard(
              colors,
              LucideIcons.star,
              rated == 0 ? '—' : (sum / rated).toStringAsFixed(2),
              'Mean score',
              iconColor: colors.star,
            ),
            statCard(
              colors,
              isAnime ? LucideIcons.play : LucideIcons.book,
              number(progress),
              isAnime ? 'Episodes' : 'Chapters',
            ),
            if (isAnime)
              statCard(
                colors,
                LucideIcons.clock,
                days == null ? '—' : '${days.toStringAsFixed(1)} d',
                'Watch time',
              )
            else
              statCard(colors, LucideIcons.library, number(volumes), 'Volumes'),
            statCard(colors, LucideIcons.circle_check, number(rated), 'Rated'),
            statCard(
              colors,
              LucideIcons.circle,
              number(scores[0]!),
              'Unrated',
              iconColor: colors.textMuted,
            ),
          ]),
        ),
        const SizedBox(height: 24),
        if (total == 0)
          const Center(child: Text('No titles to show'))
        else ...[
          if (rated > 0) ...[
            ThadamEntrance(index: 1, child: _ratingChart(colors, scores)),
            const SizedBox(height: 24),
          ],
          ThadamEntrance(
            index: 2,
            child: _statusChart(context, isAnime, statuses),
          ),
          const SizedBox(height: 12),
          ThadamEntrance(
            index: 3,
            child: statDistribution(context, [
              for (final format in sortedFormats)
                (label: format.key, count: format.value, color: colors.accent),
            ], title: 'Formats'),
          ),
        ],
      ],
    );
  }
}

Widget _ratingChart(ThadamColors colors, Map<int, int> scores) =>
    scoreDistribution(colors, [
      for (int rating = 1; rating <= 10; rating++)
        (score: rating, amount: scores[rating] ?? 0),
    ], scale: 10);

Widget _statusChart(BuildContext context, bool anime, Map<String, int> counts) {
  final labels = _states(anime);
  return statDistribution(context, [
    for (final e in counts.entries)
      (
        label: labels[e.key]!,
        count: e.value,
        color: context.thadamColors.forStatus(e.key),
      ),
  ]);
}
