import 'dart:convert';

import 'package:http/http.dart' as http;

/// Resolves an AniList title to Kitsu, then returns Kitsu episode metadata.
class KitsuService {
  static const _host = 'kitsu.io';
  static const _basePath = '/api/edge';

  Future<List<Map<String, dynamic>>> fetchEpisodes({
    int? malId,
    required List<String> titles,
    String? format,
  }) async {
    final kitsuId = await _resolveAnimeId(
      malId: malId,
      titles: titles,
      format: format,
    );
    if (kitsuId == null) return const [];
    return _fetchEpisodes(kitsuId, await _seriesRating(kitsuId));
  }

  Future<String?> _resolveAnimeId({
    int? malId,
    required List<String> titles,
    String? format,
  }) async {
    if (malId != null) {
      try {
        final response = await _get(
          Uri.https(_host, '$_basePath/mappings', {
            'filter[external_site]': 'myanimelist/anime',
            'filter[external_id]': '$malId',
            'include': 'item',
          }),
        );
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        final mappings = (body['data'] as List? ?? [])
            .whereType<Map<String, dynamic>>()
            .toList();
        if (mappings.isNotEmpty) {
          final item =
              mappings.first['relationships']?['item']?['data']
                  as Map<String, dynamic>?;
          final id = item?['id']?.toString();
          if (id != null && id.isNotEmpty) return id;
        }
      } catch (_) {
        // Title search below is the intended mapping fallback.
      }
    }

    for (final title in titles.where((title) => title.trim().isNotEmpty)) {
      try {
        final response = await _get(
          Uri.https(_host, '$_basePath/anime', {
            'filter[text]': title,
            'page[limit]': '10',
          }),
        );
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        final matches = (body['data'] as List? ?? [])
            .whereType<Map<String, dynamic>>()
            .where((anime) {
              final attributes =
                  anime['attributes'] as Map<String, dynamic>? ?? {};
              return _matchesTitle(attributes, titles) &&
                  _matchesFormat(attributes['subtype'] as String?, format);
            })
            .toList();
        // A title-only match can be a sequel, remake, or film. Never choose
        // one silently when Kitsu returns more than one equally valid record.
        if (matches.isNotEmpty) return matches.first['id']?.toString();
      } catch (_) {
        // Try the next AniList title variant before reporting no match.
      }
    }
    return null;
  }

  Future<String?> _seriesRating(String kitsuId) async {
    try {
      final response = await _get(
        Uri.https(_host, '$_basePath/anime/$kitsuId'),
      );
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      return body['data']?['attributes']?['averageRating']?.toString();
    } catch (_) {
      return null;
    }
  }

  Future<List<Map<String, dynamic>>> _fetchEpisodes(
    String kitsuId,
    String? seriesRating,
  ) async {
    final episodes = <Map<String, dynamic>>[];
    const limit = 20;
    for (var offset = 0; offset < 1000; offset += limit) {
      final response = await _get(
        Uri.https(_host, '$_basePath/episodes', {
          'filter[media_id]': kitsuId,
          'page[limit]': '$limit',
          'page[offset]': '$offset',
          'sort': 'number',
        }),
      );
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final page = (body['data'] as List? ?? [])
          .whereType<Map<String, dynamic>>()
          .toList();
      if (page.isEmpty) break;
      for (final item in page) {
        final attributes = item['attributes'] as Map<String, dynamic>? ?? {};
        final number =
            (attributes['number'] as num?)?.toInt() ?? episodes.length + 1;
        episodes.add({
          'mal_id': number,
          'title': attributes['canonicalTitle'] as String? ?? 'Episode $number',
          'title_japanese':
              (attributes['titles'] as Map<String, dynamic>?)?['ja_jp'],
          'description': attributes['synopsis'] ?? attributes['description'],
          'aired': attributes['airdate'],
          'duration': attributes['length'],
          'score': attributes['averageRating']?.toString() ?? seriesRating,
          'thumbnail':
              (attributes['thumbnail'] as Map<String, dynamic>?)?['original'],
        });
      }
      if (page.length < limit) break;
    }
    return episodes;
  }

  bool _matchesTitle(Map<String, dynamic> attributes, List<String> titles) {
    final titleMap = attributes['titles'] as Map<String, dynamic>? ?? {};
    final candidates = <String>[
      attributes['canonicalTitle'] as String? ?? '',
      ...titleMap.values.whereType<String>(),
    ].map(_normalise).where((title) => title.isNotEmpty).toSet();
    final wanted = titles
        .map(_normalise)
        .where((title) => title.isNotEmpty)
        .toSet();
    return candidates.any(wanted.contains);
  }

  bool _matchesFormat(String? subtype, String? format) {
    if (format == null || format.isEmpty || subtype == null) return true;
    final expected = switch (format.toUpperCase()) {
      'TV' => 'tv',
      'MOVIE' => 'movie',
      'ONA' => 'ona',
      'OVA' => 'ova',
      'SPECIAL' => 'special',
      _ => '',
    };
    return expected.isEmpty || subtype.toLowerCase() == expected;
  }

  String _normalise(String text) =>
      text.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();

  Future<http.Response> _get(Uri uri) async {
    final response = await http
        .get(uri, headers: const {'Accept': 'application/vnd.api+json'})
        .timeout(const Duration(seconds: 12));
    if (response.statusCode != 200)
      throw Exception('Kitsu request failed (${response.statusCode})');
    return response;
  }
}
