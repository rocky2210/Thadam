part of 'shell.dart';

const _seasons = ['winter', 'spring', 'summer', 'fall'];
const _sorts = {
  '': ('Popular', LucideIcons.trending_up),
  'members_gained_7d': ('Trending', LucideIcons.flame),
  'score': ('Top Rated', LucideIcons.star),
  'top100': ('Top 100', LucideIcons.trophy),
  'favorites': ('Most favorited', LucideIcons.heart),
  'start_date': ('Newest releases', LucideIcons.arrow_down),
  'oldest': ('Oldest releases', LucideIcons.arrow_up),
  'title': ('Title A–Z', LucideIcons.arrow_up_down),
};
String _label(String value) => switch (value) {
  'tv' || 'ona' || 'ova' || 'pv' || 'cm' => value.toUpperCase(),
  'lightnovel' => 'Light novel',
  'oneshot' => 'One-shot',
  'tv_special' => 'TV special',
  'complete' => 'Completed',
  '' => 'Any',
  _ => value[0].toUpperCase() + value.substring(1).replaceAll('_', ' '),
};

typedef _Choices = Map<String, String>;
Future<_Choices?> _filters(
  BuildContext context,
  bool anime,
  _Choices current, {
  bool library = false,
}) {
  final draft = {...current};
  final now = DateTime.now();
  return showModalBottomSheet<_Choices>(
    context: context,
    sheetAnimationStyle: context.thadamAnimationStyle,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => StatefulBuilder(
      builder: (context, update) {
        void set(String key, String value) => update(() {
          if (value.isEmpty) {
            draft.remove(key);
          } else {
            draft[key] = value;
          }
          if (key == 'season' && value.isNotEmpty) {
            draft.putIfAbsent('year', () => now.year.toString());
          }
          if (key == 'year' && value.isEmpty) draft.remove('season');
        });
        Widget options(
          String title,
          String key,
          List<String> options, {
          Map<String, String> labels = const {},
        }) => filterSection(context, title, [
          for (final value in [if (library) '', ...options])
            ThadamOutlineChip(
              label: labels[value] ?? _label(value),
              selected: (draft[key] ?? '') == value,
              vibrant: true,
              tint: key == 'season' ? seasonColors[value.toUpperCase()] : null,
              onTap: () =>
                  set(key, !library && draft[key] == value ? '' : value),
            ),
        ]);
        Widget categories(String label, String group) => _Load(
          () => catalog.get(
            'genres/${_kind(anime)}',
            query: {'filter': group, ..._safe},
          ),
          (result, _) => filterSection(context, label, [
            for (final genre in rows(result['data']))
              if (genre['mal_id'] is int &&
                  genre['name'] is String &&
                  (SettingsManager().showAdultContent ||
                      genre['name'] != 'Hentai'))
                ThadamOutlineChip(
                  label: genre['name'],
                  selected: draft.containsKey("genre:${genre['mal_id']}"),
                  vibrant: true,
                  onTap: () {
                    final id = "genre:${genre['mal_id']}";
                    set(id, draft.containsKey(id) ? '' : genre['name']);
                  },
                ),
          ]),
          key: ValueKey(group),
        );
        final active = anime ? 'airing' : 'publishing';
        final airing = draft['status'] == active && draft['sort'] == null;
        return CatalogFilters(
          sections: [
            if (library) ...[
              options(
                'Sort by',
                'order',
                ['finished', 'release', 'title', 'score', 'progress'],
                labels: {
                  '': 'Last updated',
                  'finished': 'Recently completed',
                  'release': 'Release date',
                },
              ),
              options(
                'Order',
                'direction',
                ['reverse'],
                labels: {
                  '': draft['order'] == 'title' ? 'Ascending' : 'Descending',
                  'reverse': draft['order'] == 'title'
                      ? 'Descending'
                      : 'Ascending',
                },
              ),
            ] else
              categories('Genre', 'genres'),
            options(
              'Format',
              'type',
              anime
                  ? [
                      'tv',
                      'movie',
                      'ova',
                      'ona',
                      'special',
                      'tv_special',
                      'music',
                      if (!library) ...['pv', 'cm'],
                    ]
                  : [
                      'manga',
                      'novel',
                      'lightnovel',
                      'manhwa',
                      'manhua',
                      'oneshot',
                      'doujin',
                    ],
            ),
            if (!library) ...[
              categories('Tags', 'themes'),
              categories('Demographics', 'demographics'),
              if (SettingsManager().showAdultContent)
                categories('Explicit genres', 'explicit_genres'),
              options('Season', 'season', _seasons),
              Text(
                'Year',
                style: TextStyle(
                  color: context.thadamColors.textMuted,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height:
                    ThadamOutlineChip.minHeight *
                    MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 3.0),
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: now.year + 3 - 1900,
                  itemBuilder: (context, index) {
                    final year = '${now.year + 2 - index}';
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ThadamOutlineChip(
                        label: year,
                        selected: draft['year'] == year,
                        vibrant: true,
                        onTap: () =>
                            set('year', draft['year'] == year ? '' : year),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 22),
            ],
            options('Status', 'status', [
              anime ? 'airing' : 'publishing',
              'complete',
              'upcoming',
              if (!anime) ...['hiatus', 'discontinued'],
            ]),
            options(
              library ? 'My minimum score' : 'Minimum score',
              'min_score',
              [for (int i = 1; i <= 10; i++) '$i'],
            ),
            if (!library)
              filterSection(context, 'Sort by', [
                for (final e in _sorts.entries)
                  ThadamOutlineChip(
                    label: e.value.$1,
                    icon: e.value.$2,
                    selected: !airing && (draft['sort'] ?? '') == e.key,
                    vibrant: true,
                    onTap: () {
                      if (airing && e.key.isEmpty) draft.remove('status');
                      set('sort', e.key);
                    },
                  ),
                ThadamOutlineChip(
                  label: anime ? 'Airing' : 'Publishing',
                  icon: LucideIcons.radio,
                  selected: airing,
                  vibrant: true,
                  onTap: () {
                    draft.remove('sort');
                    set('status', airing ? '' : active);
                  },
                ),
              ])
            else
              options('Rating', 'rating', ['rated', 'unrated']),
          ],
          onReset: () => update(draft.clear),
          onApply: () => Navigator.pop(ctx, draft),
        );
      },
    ),
  );
}

Widget _filterButton(
  BuildContext context,
  _Choices values,
  VoidCallback open,
) => IconButton(
  tooltip: 'Filters',
  onPressed: open,
  icon: Badge(
    isLabelVisible: values.isNotEmpty,
    backgroundColor: context.thadamColors.accent,
    child: const Icon(LucideIcons.sliders_horizontal),
  ),
);

List<Json> _sortedLibrary(List<Json> items, bool anime, _Choices filters) {
  if (filters.isEmpty) return items;
  final output = items.where((row) {
    final node = object(row['node']), entry = object(row['list_status']);
    final score = entry['score'] as int? ?? 0;
    final type = switch (node['media_type']) {
      'light_novel' => 'lightnovel',
      'one_shot' => 'oneshot',
      'doujinshi' => 'doujin',
      final v => v,
    };
    final status = switch (node['status']) {
      'currently_airing' => 'airing',
      'currently_publishing' => 'publishing',
      'finished_airing' || 'finished_publishing' => 'complete',
      'not_yet_aired' || 'not_yet_published' => 'upcoming',
      'on_hiatus' => 'hiatus',
      final v => v,
    };
    return (filters['type'] == null || filters['type'] == type) &&
        (filters['status'] == null || filters['status'] == status) &&
        score >= (int.tryParse(filters['min_score'] ?? '') ?? 0) &&
        (filters['rating'] == null ||
            (filters['rating'] == 'rated') == (score > 0));
  }).toList();
  final order = filters['order'];
  final direction = (order == 'title') != (filters['direction'] == 'reverse')
      ? 1
      : -1;
  output.sort((a, b) {
    final x = object(a['list_status']), y = object(b['list_status']);
    int byDate(dynamic a, dynamic b) =>
        (a ?? '').toString().compareTo((b ?? '').toString());
    final cmp = switch (order) {
      'title' => _item(a['node'], anime).title.toLowerCase().compareTo(
        _item(b['node'], anime).title.toLowerCase(),
      ),
      'release' => byDate(a['node']['start_date'], b['node']['start_date']),
      'finished' => byDate(x['finish_date'], y['finish_date']),
      'score' => (x['score'] as int? ?? 0).compareTo(y['score'] ?? 0),
      'progress' => _progress(x, anime).compareTo(_progress(y, anime)),
      _ => byDate(x['updated_at'], y['updated_at']),
    };
    return cmp == 0
        ? (a['node']['id'] as int).compareTo(b['node']['id'])
        : cmp * direction;
  });
  return output;
}
