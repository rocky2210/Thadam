part of 'shell.dart';

// Batch the titles on each page. The main catalog can render immediately,
// even if a selected service is unavailable or rate limited.
mixin _StreamingCards<T extends StatefulWidget> on State<T> {
  final _ids = <int>{};
  final _matches = <String, Set<int>>{};
  int _generation = 0;
  late String _selection;
  final _settings = SettingsManager();
  @override
  void initState() {
    super.initState();
    _selection = _settings.streamingServices.join(',');
    _settings.addListener(_onServices);
  }

  @override
  void dispose() {
    _settings.removeListener(_onServices);
    super.dispose();
  }

  void _onServices() {
    final next = _settings.streamingServices.join(',');
    if (next == _selection ||
        _settings.activeProvider != AppServiceProvider.myanimelist) {
      return;
    }
    _selection = next;
    setState(() {
      _generation++;
      _matches.clear();
    });
    unawaited(_lookup(_ids.toList(), _generation));
  }

  void trackCards(Iterable<MediaItem> items, {bool reset = false}) {
    if (reset) {
      _generation++;
      _ids.clear();
      _matches.clear();
    }
    final ids = [
      for (final item in items)
        if (item.type == 'ANIME' && _ids.add(item.id)) item.id,
    ];
    if (ids.isNotEmpty) unawaited(_lookup(ids, _generation));
  }

  Future<void> _lookup(List<int> ids, int generation) async {
    final selected = _settings.streamingServices;
    for (final service in malServices.where((s) => selected.contains(s.key))) {
      for (int i = 0; i < ids.length; i += 100) {
        if (!mounted || generation != _generation) return;
        final batch = ids.skip(i).take(100).toSet();
        try {
          final result = await catalog.get(
            'anime',
            query: {
              'ids': batch.join(','),
              'streaming_service': service.name,
              'limit': '100',
              ..._safe,
            },
          );
          if (!mounted || generation != _generation) return;
          final hits = rows(result['data'])
              .map((r) => r['mal_id'])
              .whereType<int>()
              .where(batch.contains)
              .toSet();
          if (hits.isNotEmpty) {
            setState(
              () => _matches.putIfAbsent(service.key, () => {}).addAll(hits),
            );
          }
        } on MyAnimeListError {
          continue;
        }
      }
    }
  }

  MediaItem withServices(MediaItem item) {
    if (item.type != 'ANIME') return item;
    final services = [
      for (final s in malServices)
        if (_matches[s.key]?.contains(item.id) == true) s,
    ];
    if (services.isEmpty) return item;
    return MediaItem(
      id: item.id,
      title: item.title,
      type: item.type,
      coverImage: item.coverImage,
      bannerImage: item.bannerImage,
      status: item.status,
      format: item.format,
      episodes: item.episodes,
      chapters: item.chapters,
      averageScore: item.averageScore,
      isAdult: item.isAdult,
      userStatus: item.userStatus,
      streamingServices: services,
    );
  }
}
