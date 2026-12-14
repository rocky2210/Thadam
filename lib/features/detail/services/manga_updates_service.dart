import 'dart:convert';

import 'package:thadam/core/cache/feed_disk_cache.dart';
import 'package:http/http.dart' as http;

class MangaPublication {
  MangaPublication.fromJson(Map<String, dynamic> json)
    : id = json['series_id'] as int,
      serialization = _label(json['status']),
      latestChapter = _label(json['latest_chapter']),
      licensed = json['licensed'] as bool?,
      source = _sourceUri(json['url']),
      publishers = [
        for (final publisher in _records(json['publishers']))
          if (_label(publisher['publisher_name']) case final name?)
            (name: name, type: _label(publisher['type'])),
      ];

  final int id;
  final String? serialization;
  final String? latestChapter;
  final bool? licensed;
  final Uri? source;
  final List<({String name, String? type})> publishers;
}

class MangaRelease {
  MangaRelease.fromJson(Map<String, dynamic> json)
    : id = json['id'] as int,
      volume = _label(json['volume']),
      chapter = _label(json['chapter']),
      date = DateTime.tryParse(_label(json['release_date']) ?? ''),
      groups = [
        for (final group in _records(json['groups']))
          if (_label(group['name']) case final name?) name,
      ];

  final int id;
  final String? volume;
  final String? chapter;
  final DateTime? date;
  final List<String> groups;
}

class MangaReleasePage {
  MangaReleasePage.fromJson(Map<String, dynamic> json)
    : releases = [
        for (final hit in _records(json['results']))
          MangaRelease.fromJson(hit['record'] as Map<String, dynamic>),
      ],
      hasMore =
          (json['page'] as int) * (json['per_page'] as int) <
          (json['total_hits'] as int);

  final List<MangaRelease> releases;
  final bool hasMore;
}

class MangaUpdatesService {
  MangaUpdatesService(this._cache);

  final FeedDiskCache _cache;
  Future<void> _previousRequest = Future.value();

  Future<MangaPublication?> fetchPublication(Map<String, dynamic> media) async {
    final linkedId = _linkedSeriesId(media['externalLinks']);
    final id = linkedId ?? await _matchByTitle(media);
    if (id == null) return null;

    return _cache.load(
      bucket: FeedCacheBucket.publication,
      key: 'mangaupdates-series-$id',
      freshness: const Duration(hours: 24),
      fetch: () => _request('/series/$id'),
      decode: MangaPublication.fromJson,
    );
  }

  Future<MangaReleasePage> fetchReleases(int id, int page) {
    return _cache.load(
      bucket: FeedCacheBucket.publication,
      key: 'mangaupdates-releases-$id',
      page: page,
      freshness: const Duration(hours: 1),
      fetch: () => _request('/releases/search', {
        'search': '$id',
        'search_type': 'series',
        'page': page,
        'perpage': 25,
        'orderby': 'date',
        'asc': 'desc',
      }),
      decode: MangaReleasePage.fromJson,
    );
  }

  Future<int?> _matchByTitle(Map<String, dynamic> media) async {
    final title = media['title'] as Map<String, dynamic>? ?? const {};
    final titles = <String, String>{};
    for (final key in ['english', 'romaji', 'native']) {
      final value = _label(title[key]);
      if (value != null) {
        titles.putIfAbsent(_normalizeTitle(value), () => value);
      }
    }
    titles.remove('');
    if (titles.isEmpty) return null;

    final year = (media['startDate'] as Map<String, dynamic>?)?['year'] as int?;
    return _cache.load(
      bucket: FeedCacheBucket.publication,
      key:
          'mangaupdates-match-v1-${media['id']}-$year-${titles.keys.join('|')}',
      freshness: const Duration(hours: 24),
      fetch: () async {
        for (final query in titles.values) {
          final response = await _request('/series/search', {
            'search': query,
            'page': 1,
            'perpage': 20,
          });
          final matches = <int>{};
          for (final hit in _records(response['results'])) {
            final record = hit['record'];
            if (record is! Map<String, dynamic>) continue;
            final name = _label(record['title']);
            final id = record['series_id'];
            final recordYear = int.tryParse(_label(record['year']) ?? '');
            if (id is int &&
                name != null &&
                titles.containsKey(_normalizeTitle(name)) &&
                (year == null ||
                    recordYear == null ||
                    (recordYear - year).abs() <= 1)) {
              matches.add(id);
            }
          }
          if (matches.length == 1) return {'id': matches.single};
          if (matches.length > 1) break;
        }
        return {'id': null};
      },
      decode: (json) => json['id'] as int?,
    );
  }

  int? _linkedSeriesId(Object? links) {
    for (final link in _records(links)) {
      final uri = _sourceUri(link['url']);
      if (uri == null || uri.pathSegments.length < 2) continue;
      if (uri.pathSegments.first != 'series') continue;
      final id = int.tryParse(uri.pathSegments[1], radix: 36);
      if (id != null && id > 0) return id;
    }
    return null;
  }

  Future<Map<String, dynamic>> _request(
    String path, [
    Map<String, Object>? body,
  ]) {
    final request = _previousRequest.then((_) async {
      final uri = Uri.https('api.mangaupdates.com', '/v1$path');
      const headers = {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'User-Agent': 'Thadam',
      };
      final response =
          await (body == null
                  ? http.get(uri, headers: headers)
                  : http.post(uri, headers: headers, body: jsonEncode(body)))
              .timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) {
        throw http.ClientException(
          'MangaUpdates returned HTTP ${response.statusCode}',
          uri,
        );
      }
      return jsonDecode(utf8.decode(response.bodyBytes))
          as Map<String, dynamic>;
    });
    _previousRequest = request
        .then<void>((_) {}, onError: (Object _, StackTrace _) {})
        .then((_) => Future<void>.delayed(const Duration(milliseconds: 400)));
    return request;
  }
}

Iterable<Map<String, dynamic>> _records(Object? value) =>
    value is List ? value.whereType<Map<String, dynamic>>() : const [];

String? _label(Object? value) {
  if (value is! String && value is! num) return null;
  final text = value.toString().trim();
  return text.isEmpty ? null : text;
}

String _normalizeTitle(String title) => title.toLowerCase().replaceAll(
  RegExp(r'[^\p{L}\p{N}\p{M}]+', unicode: true),
  '',
);

Uri? _sourceUri(Object? url) {
  if (url is! String) return null;
  final uri = Uri.tryParse(url);
  if (uri == null ||
      (uri.scheme != 'https' && uri.scheme != 'http') ||
      (uri.host != 'www.mangaupdates.com' && uri.host != 'mangaupdates.com')) {
    return null;
  }
  return uri;
}
