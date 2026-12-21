part of 'shell.dart';

// One library snapshot per active MangaBaka session. Tabs and custom lists
// filter the same titles, without a separate network request for each count.
class _LibraryStore extends ChangeNotifier {
  _LibraryStore() {
    mangaBaka.revision.addListener(_invalidate);
    mangaBaka.addListener(_sessionChanged);
    SettingsManager().addListener(_sessionChanged);
  }

  int _generation = mangaBaka.generation;
  bool _adultEnabled = SettingsManager().showAdultContent;
  int _ticket = 0;
  Future<void>? _active;
  List<Json> entries = const [];
  bool ready = false;
  Object? error;

  void _sessionChanged() {
    if (_generation == mangaBaka.generation &&
        _adultEnabled == SettingsManager().showAdultContent) {
      return;
    }
    _generation = mangaBaka.generation;
    _adultEnabled = SettingsManager().showAdultContent;
    _ticket++;
    _active = null;
    entries = const [];
    ready = false;
    error = null;
    notifyListeners();
  }

  void _invalidate() {
    final change = mangaBaka.revision.value;
    if (change == null) return;
    if (!ready || _active != null) {
      if (_active != null || error != null) refresh();
      return;
    }
    final index = entries.indexWhere((row) => row['series']['id'] == change.id);
    if (index < 0) {
      if (change.changes != null) refresh();
      return;
    }
    final updated = [...entries];
    final row = updated.removeAt(index);
    final patch = change.changes;
    if (patch != null) {
      final ids = patch['lists'] as List?;
      updated.insert(0, <String, dynamic>{
        ...row,
        'entry': <String, dynamic>{...object(row['entry']), ...patch},
        if (ids != null)
          'lists': [
            for (final id in ids) <String, dynamic>{'id': id},
          ],
      });
    }
    entries = updated;
    notifyListeners();
  }

  void ensureLoaded() {
    if (!ready && _active == null && mangaBaka.connected) {
      _active = _load(++_ticket);
    }
  }

  Future<void> refresh() {
    error = null;
    final future = _active = _load(++_ticket);
    notifyListeners();
    return future;
  }

  Future<void> _load(int ticket) async {
    final found = <int, Json>{};
    try {
      for (var page = 1; ; page++) {
        final result = await mangaBaka.request(
          '/v2/my/library',
          query: {
            ..._ratings,
            'sort_by': 'updated_at_desc',
            'limit': '100',
            'page': '$page',
          },
        );
        if (ticket != _ticket) return;
        final batch = rows(result['data']);
        for (final row in batch) {
          final series = object(row['series']);
          if (series['id'] is! int || !_allowed(series)) continue;
          // Retain only the fields needed for cards, filtering and sorting.
          final entry = object(row['entry']);
          found[series['id']] = {
            'series': <String, dynamic>{
              for (final key in [
                'id',
                'titles',
                'cover',
                'original_language',
                'content_rating',
                'status',
                'type',
                'rating',
                'total_chapters',
                'final_volume',
              ])
                key: series[key],
            },
            'entry': <String, dynamic>{
              for (final key in [
                'id',
                'state',
                'created_at',
                'priority',
                'progress_chapter',
                'progress_volume',
                'rating',
                'is_private',
                'number_of_rereads',
              ])
                key: entry[key],
            },
            'lists': row['lists'],
          };
        }
        if (result['pagination']?['next'] == null || batch.isEmpty) break;
        if (page == 1 && !ready) {
          entries = found.values.toList();
          notifyListeners();
        }
      }
      entries = found.values.toList();
      error = null;
      ready = true;
    } catch (e) {
      if (ticket == _ticket) error = e;
    } finally {
      if (ticket == _ticket) {
        _active = null;
        notifyListeners();
      }
    }
  }

  Map<String, List<Json>> groups({
    required bool custom,
    required bool privateOnly,
    int? listId,
    required String search,
    String? format,
    String? publication,
    String? sort,
  }) {
    final query = search.toLowerCase();
    final all = entries.where((row) {
      if (privateOnly && row['entry']['is_private'] != true) return false;
      if (custom &&
          !rows(
            row['lists'],
          ).any((list) => listId == null || list['id'] == listId)) {
        return false;
      }
      final series = object(row['series']);
      if (format != null && series['type'] != format) return false;
      if (publication != null && series['status'] != publication) return false;
      return query.isEmpty ||
          rows(
            series['titles'],
          ).any((t) => t['title'].toString().toLowerCase().contains(query));
    }).toList();
    if (sort == 'title_asc') {
      final titles = {
        for (final row in all) row: _title(row['series']).toLowerCase(),
      };
      all.sort((a, b) => titles[a]!.compareTo(titles[b]!));
    } else if (sort == 'created_at_desc') {
      all.sort(
        (a, b) => (b['entry']['created_at'] as String? ?? '').compareTo(
          a['entry']['created_at'] ?? '',
        ),
      );
    } else if (sort == 'my_rating_desc' || sort == 'priority_desc') {
      final field = sort == 'my_rating_desc' ? 'rating' : 'priority';
      all.sort(
        (a, b) => ((b['entry'][field] as num?) ?? 0).compareTo(
          a['entry'][field] ?? 0,
        ),
      );
    }
    final groups = {'ALL': all, for (final key in _states.keys) key: <Json>[]};
    for (final row in all) {
      groups[row['entry']['state']]?.add(row);
    }
    return groups;
  }

  @override
  void dispose() {
    _ticket++;
    mangaBaka.revision.removeListener(_invalidate);
    mangaBaka.removeListener(_sessionChanged);
    SettingsManager().removeListener(_sessionChanged);
    super.dispose();
  }
}
