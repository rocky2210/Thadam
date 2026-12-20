import 'dart:convert';

import 'package:thadam/core/cache/feed_disk_cache.dart';
import 'package:thadam/core/network/anilist_client.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/features/home/models/home_models.dart';
import 'package:thadam/features/home/models/catalog_media.dart';

class HomeService {
  final AnilistClient _client;
  final FeedDiskCache _diskCache;

  HomeService({required AnilistClient client, required FeedDiskCache diskCache})
    : _client = client,
      _diskCache = diskCache;

  static const _sections = {
    'trending': ('TRENDING_DESC', ''),
    'popularThisSeason': (
      'POPULARITY_DESC',
      r'season: $currentSeason, seasonYear: $currentYear, ',
    ),
    'upcomingNextSeason': (
      'POPULARITY_DESC',
      r'season: $nextSeason, seasonYear: $nextYear, status: NOT_YET_RELEASED, ',
    ),
    'mostPopular': ('POPULARITY_DESC', ''),
    'topRated': ('SCORE_DESC', ''),
  };

  static String _sectionQuery(
    String alias,
    (String, String) section, {
    required bool adult,
  }) =>
      '$alias: Page(page: 1, perPage: 15) '
      '${adult ? r'@include(if: $includeAdult)' : ''} { '
      'media(${section.$2}sort: ${section.$1}, '
      'type: \$type, isAdult: $adult) { ...HomeMedia } }';

  static final String _query = [
    r'''
  query HomeQuery(
    $type: MediaType,
    $includeAdult: Boolean!,
    $currentSeason: MediaSeason,
    $currentYear: Int,
    $nextSeason: MediaSeason,
    $nextYear: Int
  ) {
    ''',
    for (final entry in _sections.entries) ...[
      _sectionQuery(entry.key, entry.value, adult: false),
      _sectionQuery('${entry.key}Adult', entry.value, adult: true),
    ],
    r'''
  }

  fragment HomeMedia on Media {
    id
    title { romaji english native }
    coverImage { large }
    bannerImage
    type
    status
    format
    episodes
    chapters
    averageScore
    popularity
    trending
    isAdult
    externalLinks { site icon color type isDisabled }
    mediaListEntry { status }
  }
    ''',
  ].join('\n');

  static const String _recommendationsQuery = r'''
  query CompletedRecommendations($userId: Int, $type: MediaType) {
    MediaListCollection(userId: $userId, type: $type, status: COMPLETED, perChunk: 20, chunk: 1) {
      lists {
        entries {
          media {
            recommendations(page: 1, perPage: 4, sort: RATING_DESC) {
              nodes {
                mediaRecommendation {
                  id
                  title { romaji english native }
                  coverImage { large }
                  bannerImage
                  type
                  status
                  format
                  episodes
                  chapters
                  averageScore
                  isAdult
                  externalLinks { site icon color type isDisabled }
                  mediaListEntry { status }
                }
              }
            }
          }
        }
      }
    }
  }
  ''';

  Future<HomeData> fetchHome({
    String type = 'ANIME',
    bool refresh = false,
    void Function(HomeData)? onAvailable,
  }) async {
    final settings = SettingsManager();
    final includeAdult = settings.showAdultContent;
    final viewerId = _client.viewerId;
    final season = _seasonFor(DateTime.now());
    final next = _nextSeason(season.$1, season.$2);
    final variables = {
      'type': type,
      'includeAdult': includeAdult,
      'currentSeason': season.$1,
      'currentYear': season.$2,
      'nextSeason': next.$1,
      'nextYear': next.$2,
    };
    final cacheVariables = {
      for (final entry in variables.entries)
        if (entry.key == 'includeAdult' && !includeAdult)
          'isAdult': false
        else
          entry.key: entry.value,
    };

    var hasCachedCatalog = false;
    final result = await _diskCache.load(
      bucket: FeedCacheBucket.home,
      key: jsonEncode([
        viewerId,
        settings.defaultTitleLanguage.name,
        cacheVariables,
      ]),
      freshness: const Duration(minutes: 5),
      refresh: refresh,
      canStore: () => _client.viewerId == viewerId,
      onCached: (value) {
        hasCachedCatalog = value.hasTitles;
        if (_client.viewerId == viewerId) onAvailable?.call(value);
      },
      fetch: () async {
        if (_client.viewerId != viewerId) {
          throw const AnilistException('The active account changed.');
        }
        final feed = _client.query(_query, variables: variables);
        final recommendations = viewerId == null
            ? null
            : _client
                  .query(
                    _recommendationsQuery,
                    variables: {'userId': viewerId, 'type': type},
                  )
                  .onError((_, _) => const <String, dynamic>{});
        final catalog = await feed;
        if (recommendations != null &&
            !hasCachedCatalog &&
            _client.viewerId == viewerId) {
          onAvailable?.call(_decodeHome({'feed': catalog}, includeAdult));
        }
        return {
          'feed': catalog,
          if (recommendations != null) 'recommendations': await recommendations,
        };
      },
      decode: (payload) => _decodeHome(payload, includeAdult),
    );
    if (_client.viewerId != viewerId) {
      throw const AnilistException('The active account changed.');
    }
    return result;
  }

  HomeData _decodeHome(Map<String, dynamic> payload, bool includeAdult) {
    final data = payload['feed'] as Map<String, dynamic>;
    List<MediaItem> parseList(String section) {
      return mergeCatalogMedia(
        catalogPageMedia(data[section], adult: false),
        catalogPageMedia(data['${section}Adult'], adult: true),
        _sections[section]!.$1,
      ).map(MediaItem.fromJson).toList();
    }

    return HomeData(
      recommended: _decodeRecommendations(
        payload['recommendations'] as Map<String, dynamic>?,
        includeAdult,
      ),
      trending: parseList('trending'),
      popularThisSeason: parseList('popularThisSeason'),
      upcomingNextSeason: parseList('upcomingNextSeason'),
      mostPopular: parseList('mostPopular'),
      topRated: parseList('topRated'),
    );
  }

  List<MediaItem> _decodeRecommendations(
    Map<String, dynamic>? data,
    bool includeAdult,
  ) {
    final recommended = <MediaItem>[];
    final seen = <int>{};
    final lists = (data?['MediaListCollection']?['lists'] as List?) ?? [];
    for (final list in lists.whereType<Map<String, dynamic>>()) {
      final entries = (list['entries'] as List?) ?? [];
      for (final entry in entries.whereType<Map<String, dynamic>>()) {
        final nodes =
            (entry['media']?['recommendations']?['nodes'] as List?) ?? [];
        for (final node in nodes.whereType<Map<String, dynamic>>()) {
          final raw = node['mediaRecommendation'];
          if (raw is Map<String, dynamic>) {
            final item = MediaItem.fromJson(raw);
            if ((includeAdult || item.isAdult == false) && seen.add(item.id)) {
              recommended.add(item);
            }
            if (recommended.length >= 15) break;
          }
        }
        if (recommended.length >= 15) break;
      }
      if (recommended.length >= 15) break;
    }
    return recommended;
  }

  (String, int) _seasonFor(DateTime date) {
    final month = date.month;
    if (month <= 3) return ('WINTER', date.year);
    if (month <= 6) return ('SPRING', date.year);
    if (month <= 9) return ('SUMMER', date.year);
    return ('FALL', date.year);
  }

  (String, int) _nextSeason(String season, int year) {
    return switch (season) {
      'WINTER' => ('SPRING', year),
      'SPRING' => ('SUMMER', year),
      'SUMMER' => ('FALL', year),
      _ => ('WINTER', year + 1),
    };
  }
}
