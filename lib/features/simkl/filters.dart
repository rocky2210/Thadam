part of 'shell.dart';

class _Filters {
  String animation = 'Any';
  String sort = 'Default',
      year = 'Any',
      genre = 'Any',
      tracking = 'Any',
      rating = 'Any';
  bool get active =>
      sort != 'Default' ||
      [year, genre, animation, tracking, rating].any((v) => v != 'Any');
  List<TitleData> apply(Iterable<TitleData> source, bool library) {
    final selectedGenre = genre.trim().toLowerCase();
    double score(TitleData t) =>
        library ? (simkl.entry(t)?.rating ?? 0).toDouble() : t.score ?? 0;
    final result = source.where((t) {
      final e = simkl.entry(t);
      if (year != 'Any' && t.year != year) return false;
      if (library && animation != 'Any' && t.kind != Kind.anime) {
        final animated = simkl.isAnimated(t);
        if (animated == null || animated != (animation == 'Animation only')) {
          return false;
        }
      }
      if (genre != 'Any' &&
          !t.genres.any((g) => g.trim().toLowerCase() == selectedGenre)) {
        return false;
      }
      if (tracking == 'In my list' && e == null ||
          tracking == 'Not in my list' && e != null) {
        return false;
      }
      if (rating == 'Unrated') return score(t) == 0;
      return rating == 'Any' ||
          score(t) >= int.parse(rating[0]) * (library ? 1 : 10);
    }).toList();
    if (sort != 'Default') {
      result.sort(
        (a, b) => switch (sort) {
          'Title' => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
          'Newest' => b.year.compareTo(a.year),
          'Progress' => (simkl.entry(b)?.count ?? 0).compareTo(
            simkl.entry(a)?.count ?? 0,
          ),
          'Last watched' =>
            (simkl.entry(b)?.raw['last_watched_at'] ?? '').toString().compareTo(
              (simkl.entry(a)?.raw['last_watched_at'] ?? '').toString(),
            ),
          _ => score(b).compareTo(score(a)),
        },
      );
    }
    return result;
  }
}

Future<_Filters?> _filterSheet(
  BuildContext context,
  _Filters current,
  List<TitleData> items,
  bool library,
  Kind kind,
) {
  var draft = _Filters()
    ..sort = current.sort
    ..year = current.year
    ..genre = current.genre
    ..animation = current.animation
    ..tracking = current.tracking
    ..rating = current.rating;
  final years =
      items.map((e) => e.year).where((v) => v.isNotEmpty).toSet().toList()
        ..sort((a, b) => b.compareTo(a));
  final genres = {
    if (current.genre != 'Any') current.genre,
    ...items.expand((e) => e.genres),
  }.toList()..sort();
  return showModalBottomSheet<_Filters>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    sheetAnimationStyle: context.thadamAnimationStyle,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, update) {
        Widget options(
          String title,
          List<String> values,
          String value,
          ValueChanged<String> change,
        ) => filterSection(ctx, title, [
          for (final v in values)
            ThadamOutlineChip(
              label: v,
              selected: value == v,
              vibrant: true,
              onTap: () => update(() => change(v)),
            ),
        ]);
        return CatalogFilters(
          onReset: () => update(() => draft = _Filters()),
          onApply: () => Navigator.pop(ctx, draft),
          sections: [
            options(
              'Sort by',
              [
                'Default',
                'Title',
                'Newest',
                if (library) ...[
                  'Last watched',
                  'Progress',
                  'My score',
                ] else
                  'Rating',
              ],
              draft.sort,
              (v) => draft.sort = v,
            ),
            if (library && kind != Kind.anime)
              options(
                'Animation',
                ['Any', 'Animation only', 'Exclude animation'],
                draft.animation,
                (v) => draft.animation = v,
              ),
            if (!library)
              options(
                'Library',
                ['Any', 'In my list', 'Not in my list'],
                draft.tracking,
                (v) => draft.tracking = v,
              ),
            options(
              library ? 'My score' : 'Rating',
              ['Any', '9+', '8+', '7+', '6+', 'Unrated'],
              draft.rating,
              (v) => draft.rating = v,
            ),
            if (years.isNotEmpty || draft.year != 'Any')
              options(
                'Year',
                ['Any', ...years],
                draft.year,
                (v) => draft.year = v,
              ),
            if (genres.isNotEmpty || draft.genre != 'Any')
              options(
                'Genre',
                ['Any', ...genres],
                draft.genre,
                (v) => draft.genre = v,
              ),
          ],
        );
      },
    ),
  );
}
