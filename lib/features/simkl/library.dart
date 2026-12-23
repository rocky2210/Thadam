part of 'client.dart';

mixin _Library on ChangeNotifier {
  Future<dynamic> request(
    String path, {
    Map<String, String> query = const {},
    Json? body,
    bool auth = false,
    bool file = false,
  });
  Future<File?> _cache();
  int get generation;
  bool get connected;
  Map<(Kind, int), Entry> _entries = {};
  Json? _activities;
  Future<void>? _sync;
  bool get loaded => _activities != null;
  Entry? entry(TitleData t) => _entries[(t.kind, t.id)];
  Iterable<Entry> entries(Kind kind) =>
      _entries.values.where((e) => e.title.kind == kind);

  void resetLibrary() {
    _entries = {};
    _activities = null;
    _sync = null;
  }

  Iterable<Entry> _parse(Json data) sync* {
    for (final kind in Kind.values) {
      for (final row in rows(data[kind.bucket])) {
        final e = Entry(kind, row);
        if (e.title.id > 0) yield e;
      }
    }
  }

  Future<void> sync({bool refresh = false}) async {
    if (_sync != null) return _sync!;
    if (!connected || (loaded && !refresh)) return;
    final epoch = generation;
    try {
      await (_sync = _pull(epoch));
    } finally {
      if (epoch == generation) _sync = null;
    }
  }

  Future<void> _pull(int epoch) async {
    final file = await _cache();
    void check() {
      if (epoch != generation) throw StateError('Account changed');
    }

    if (!loaded && file != null && await file.exists()) {
      try {
        final Json cache = jsonDecode(await file.readAsString());
        check();
        final restored = {
          for (final e in _parse(cache)) (e.title.kind, e.title.id): e,
        };
        _activities = cache['snapshot'];
        _entries = restored;
        notifyListeners();
      } on FormatException {
        /* Rebuild an incomplete cache. */
      }
    }
    check();
    final previous = _activities;
    final Json snapshot = await request('/sync/activities', auth: true);
    check();
    if (previous != null &&
        previous['all'] != null &&
        previous['all'] == snapshot['all']) {
      return;
    }
    final Json delta = await request(
      '/sync/all-items',
      auth: true,
      query: {
        'extended': 'full',
        'include_all_episodes': 'yes',
        if (previous?['all'] != null) 'date_from': previous!['all'],
      },
    );
    check();
    final next = {
      ..._entries,
      for (final e in _parse(delta)) (e.title.kind, e.title.id): e,
    };
    if (previous != null &&
        ['movies', 'tv_shows', 'anime'].any(
          (k) =>
              snapshot[k]?['removed_from_list'] !=
              previous[k]?['removed_from_list'],
        )) {
      final Json ids = await request(
        '/sync/all-items',
        auth: true,
        query: {'extended': 'simkl_ids_only'},
      );
      check();
      final keys = {for (final e in _parse(ids)) (e.title.kind, e.title.id)};
      next.removeWhere((key, _) => !keys.contains(key));
    }
    _entries = next;
    _activities = snapshot;
    notifyListeners();
    if (file != null) {
      try {
        await file.writeAsString(
          jsonEncode({
            'snapshot': snapshot,
            for (final k in Kind.values)
              k.bucket: entries(k).map((e) => e.raw).toList(),
          }),
        );
      } on FileSystemException {
        /* Sync remains usable without disk cache. */
      }
    }
  }

  Future<void> save(
    TitleData t,
    Entry? original, {
    required String status,
    required int rating,
    required Set<EpisodeKey> watched,
    required DateTime Function(EpisodeKey?) watchDate,
    bool quickProgress = false,
    required bool changeMovieDate,
    bool delete = false,
  }) async {
    final epoch = generation;
    if (!connected || !loaded || entry(t) != original) {
      throw StateError('Stale entry');
    }
    Future<void> send(String endpoint, Json values) async {
      if (epoch != generation) throw StateError('Account changed');
      await request(
        '/sync/$endpoint',
        auth: true,
        body: {
          t.kind.bucket: [
            {
              'ids': {'simkl': t.id},
              ...values,
            },
          ],
        },
      );
    }

    List<Json> seasons(Set<EpisodeKey> keys, {bool dates = false}) => [
      for (final n in keys.map((e) => e.$1).toSet())
        {
          'number': n,
          'episodes': [
            for (final e in keys.where((e) => e.$1 == n))
              {
                'number': e.$2,
                if (dates) 'watched_at': watchDate(e).toUtc().toIso8601String(),
              },
          ],
        },
    ];
    final before = original?.watched ?? <EpisodeKey>{};
    final added = watched.difference(before);
    final removed = before.difference(watched);
    final movie = t.kind == Kind.movies;
    try {
      if (delete) {
        await send('history/remove', {});
        return;
      }
      if (removed.isNotEmpty) {
        await send('history/remove', {'seasons': seasons(removed)});
      }
      if (added.isNotEmpty ||
          (movie && status == 'completed' && original?.status != status)) {
        await send('history', {
          if (!quickProgress) 'status': status,
          if (movie) 'watched_at': watchDate(null).toUtc().toIso8601String(),
          if (!movie) 'seasons': seasons(added, dates: true),
        });
      } else if (original?.status != status || removed.isNotEmpty) {
        await send('add-to-list', {'to': status});
      }
      if (movie && status == 'completed' && changeMovieDate) {
        await send('history/edit-dates', {
          'watched_at': watchDate(null).toUtc().toIso8601String(),
        });
      }
      if ((original?.rating ?? 0) != rating) {
        await send(rating == 0 ? 'ratings/remove' : 'ratings', {
          if (rating > 0) 'rating': rating,
        });
      }
    } finally {
      if (epoch == generation) {
        if (_sync != null) await _sync;
        await sync(refresh: true);
      }
    }
  }
}
