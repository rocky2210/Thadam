import 'dart:convert';

import 'package:http/http.dart' as http;

import 'package:thadam/core/cache/feed_disk_cache.dart';

import 'editorial_entry.dart';

class EditorialService {
  EditorialService(this._cache);

  final FeedDiskCache _cache;

  Future<EditorialPage> fetchPage(
    EditorialFeed feed, {
    required int page,
    bool refresh = false,
  }) {
    return _cache.load(
      bucket: FeedCacheBucket.editorial,
      key: 'tenrai-sfw-list-${feed.endpoint}',
      page: page,
      freshness: const Duration(minutes: 15),
      fetch: () =>
          _get(feed.endpoint, {'page': '$page', 'limit': '25', 'sfw': 'true'}),
      decode: EditorialPage.fromJson,
      refresh: refresh,
      replacePages: refresh && page == 1,
    );
  }

  Future<EditorialDetail> fetchDetail(EditorialFeed feed, int id) {
    return _cache.load(
      bucket: FeedCacheBucket.editorial,
      key: 'tenrai-sfw-markdown-${feed.endpoint}-$id',
      freshness: const Duration(hours: 12),
      fetch: () =>
          _get('${feed.endpoint}/$id', {'format': 'markdown', 'sfw': 'true'}),
      decode: (json) =>
          EditorialDetail.fromJson(json['data'] as Map<String, dynamic>),
    );
  }

  Future<Map<String, dynamic>> _get(
    String path,
    Map<String, String> parameters,
  ) async {
    final response = await http
        .get(
          Uri.https('api.tenrai.org', '/v1/$path', parameters),
          headers: {'Accept': 'application/json'},
        )
        .timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      throw http.ClientException('Tenrai returned HTTP ${response.statusCode}');
    }

    return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
  }
}
