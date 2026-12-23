import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'client.dart';

final catalog = PublicCatalog();

/// Only public catalogue requests go through these two unauthenticated hosts.
class PublicCatalog {
  final _http = http.Client();
  final _pending = <Uri, Future<Json>>{};
  final _cache = <Uri, ({DateTime until, Json data})>{};
  DateTime _next = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime? _retryPrimary;

  Future<Json> get(String path, {Map<String, String> query = const {}}) {
    final uri = Uri.https('api.tenrai.org', '/v1/$path', query);
    final cached = _cache[uri];
    if (cached != null && cached.until.isAfter(DateTime.now())) {
      return Future.value(cached.data);
    }
    final fallback = {...query};
    if (fallback['order_by'] == 'members_gained_7d') {
      fallback['order_by'] = 'members';
    }
    final year = fallback.remove('season_year') ?? fallback.remove('year');
    final season = fallback.remove('season');
    if (year != null) fallback.putIfAbsent('start_date', () => '$year-01-01');
    final seasonal =
        path == 'anime' &&
        year != null &&
        season != null &&
        query.keys.every(
          (k) => const {
            'year',
            'season_year',
            'season',
            'order_by',
            'sort',
            'page',
            'limit',
            'sfw',
          }.contains(k),
        ) &&
        query['order_by'] == 'members';
    final backup = seasonal
        ? Uri.https('api.jikan.moe', '/v4/seasons/$year/$season', {
            for (final key in ['page', 'limit', 'sfw'])
              if (query[key] != null) key: query[key]!,
          })
        : Uri.https('api.jikan.moe', '/v4/$path', fallback);
    // Jikan provides title activity. Only Tenrai supports the ids/service
    // filters, so a generic fallback would incorrectly badge unrelated titles.
    final activity = path.endsWith('/userupdates');
    final primary = activity ? backup : uri;
    final secondary =
        activity ||
            query.containsKey('ids') ||
            query.containsKey('streaming_service')
        ? null
        : backup;
    return _pending.putIfAbsent(
      uri,
      () => _read(primary, secondary, uri).whenComplete(() {
        _pending.remove(uri);
      }),
    );
  }

  Future<Json> _read(Uri primary, Uri? fallback, Uri cacheKey) async {
    for (final url in [primary, ?fallback]) {
      if (url.host == 'api.tenrai.org' &&
          (_retryPrimary?.isAfter(DateTime.now()) ?? false)) {
        continue;
      }
      final now = DateTime.now();
      final start = _next.isAfter(now) ? _next : now;
      _next = start.add(const Duration(milliseconds: 520));
      await Future<void>.delayed(start.difference(now));
      try {
        final res = await _http.get(url).timeout(const Duration(seconds: 10));
        if (res.statusCode == 429 && url.host == 'api.tenrai.org') {
          _retryPrimary = DateTime.now().add(const Duration(minutes: 1));
        }
        if (res.statusCode != 200) continue;
        final data = object(jsonDecode(utf8.decode(res.bodyBytes)));
        final single =
            primary.path.endsWith('/full') ||
            primary.path.endsWith('/statistics');
        final payload = data['data'];
        if (single
            ? payload is! Json ||
                  (primary.path.endsWith('/full') && payload['mal_id'] is! int)
            : payload is! List) {
          continue;
        }

        if (_cache.length >= 64) _cache.remove(_cache.keys.first);
        _cache[cacheKey] = (
          until: DateTime.now().add(const Duration(minutes: 5)),
          data: data,
        );
        return data;
      } on Exception {
        continue;
      }
    }
    if (primary.path.endsWith('/userupdates')) {
      throw const MyAnimeListError('Public activity is unavailable. Retry');
    }
    throw const MyAnimeListError('Could not load the catalog. Try again.');
  }

  void clear() => _cache.clear();
}
