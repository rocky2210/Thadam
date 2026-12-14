import 'dart:convert';

import 'package:thadam/core/cache/feed_disk_cache.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/core/network/anilist_client.dart';
import 'package:thadam/features/calendar/models/schedule_models.dart';

class ScheduleService {
  final AnilistClient _client;
  final FeedDiskCache _diskCache;
  static const _cacheLifetime = Duration(minutes: 5);
  static const _cacheLimit = 14;
  final _cache =
      <(int?, String, int, int), (DateTime, List<AiringScheduleItem>)>{};
  final _pending =
      <(int?, String, int, int), Future<List<AiringScheduleItem>>>{};

  ScheduleService({
    required AnilistClient client,
    required FeedDiskCache diskCache,
  }) : _client = client,
       _diskCache = diskCache;

  static const String _query = r'''
  query UpcomingAiringSchedules(
    $page: Int,
    $perPage: Int,
    $airingAtGreater: Int,
    $airingAtLesser: Int
  ) {
    Page(page: $page, perPage: $perPage) {
      pageInfo {
        hasNextPage
      }
      airingSchedules(
        airingAt_greater: $airingAtGreater,
        airingAt_lesser: $airingAtLesser,
        sort: TIME
      ) {
        id
        airingAt
        episode
        media {
          id
          title { romaji english native }
          coverImage { large }
          bannerImage
          type
          status
          format
          episodes
          averageScore
          genres
          isAdult
          externalLinks { site icon color type isDisabled }
          mediaListEntry { id status progress }
        }
      }
    }
  }
  ''';

  Future<List<AiringScheduleItem>> fetchRange(
    DateTime start,
    DateTime end, {
    bool refresh = false,
    void Function(List<AiringScheduleItem>)? onCached,
  }) async {
    final language = SettingsManager().defaultTitleLanguage.name;
    final key = (
      _client.viewerId,
      language,
      start.millisecondsSinceEpoch ~/ 1000,
      end.millisecondsSinceEpoch ~/ 1000,
    );
    final pending = _pending[key];
    if (pending != null) return pending;
    final cached = _cache.remove(key);
    if (!refresh &&
        cached != null &&
        DateTime.now().difference(cached.$1) < _cacheLifetime) {
      _cache[key] = cached;
      return cached.$2;
    }

    final request = _diskCache.load(
      bucket: FeedCacheBucket.calendar,
      key: jsonEncode([key.$1, key.$2, key.$3, key.$4]),
      freshness: _cacheLifetime,
      refresh: refresh,
      useStaleOnError: false,
      onCached: (value) {
        if (_client.viewerId == key.$1) onCached?.call(value);
      },
      canStore: () => _client.viewerId == key.$1,
      fetch: () => _loadRange(key.$1, key.$3, key.$4),
      decode: (payload) => List<AiringScheduleItem>.unmodifiable(
        (payload['rows'] as List).whereType<Map<String, dynamic>>().map(
          AiringScheduleItem.fromJson,
        ),
      ),
    );
    _pending[key] = request;
    try {
      final items = await request;
      if (_client.viewerId != key.$1) {
        throw const AnilistException('The active account changed.');
      }
      if (SettingsManager().defaultTitleLanguage.name == language) {
        _cache[key] = (DateTime.now(), items);
        if (_cache.length > _cacheLimit) _cache.remove(_cache.keys.first);
      }
      return items;
    } finally {
      _pending.remove(key);
    }
  }

  Future<Map<String, dynamic>> _loadRange(
    int? viewerId,
    int start,
    int end,
  ) async {
    final items = <int, Map<String, dynamic>>{};
    var page = 1;
    while (true) {
      if (_client.viewerId != viewerId) {
        throw const AnilistException('The active account changed.');
      }
      final data = await _client.query(
        _query,
        variables: {
          'page': page,
          'perPage': 50,
          'airingAtGreater': start - 1,
          'airingAtLesser': end,
        },
      );
      final result = data['Page'] as Map<String, dynamic>?;
      final rows = (result?['airingSchedules'] as List? ?? const [])
          .whereType<Map<String, dynamic>>();
      for (final row in rows) {
        if (row['id'] case final int id when row['media'] != null) {
          items[id] = row;
        }
      }
      if (rows.isEmpty || result?['pageInfo']?['hasNextPage'] != true) break;
      page++;
    }
    return {'rows': items.values.toList()};
  }
}
