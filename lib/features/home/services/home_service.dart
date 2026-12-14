import 'dart:convert';

import 'package:thadam/core/cache/feed_disk_cache.dart';
import 'package:thadam/core/network/anilist_client.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/features/home/models/home_models.dart';

class HomeService {
  final AnilistClient _client;
  final FeedDiskCache _diskCache;

  HomeService({required AnilistClient client, required FeedDiskCache diskCache})
    : _client = client,
      _diskCache = diskCache;

  static const String _query = r'''
  query HomeQuery(
    $type: MediaType,
    $isAdult: Boolean,
    $currentSeason: MediaSeason,
    $currentYear: Int,
    $nextSeason: MediaSeason,
    $nextYear: Int
  ) {
    trending: Page(page: 1, perPage: 15) {
      media(sort: TRENDING_DESC, type: $type, isAdult: $isAdult) {
        ...HomeMedia
      }
    }
    popularThisSeason: Page(page: 1, perPage: 15) {
      media(season: $currentSeason, seasonYear: $currentYear, sort: POPULARITY_DESC, type: $type, isAdult: $isAdult) {
        ...HomeMedia
      }
    }
    upcomingNextSeason: Page(page: 1, perPage: 15) {
      media(season: $nextSeason, seasonYear: $nextYear, status: NOT_YET_RELEASED, sort: POPULARITY_DESC, type: $type, isAdult: $isAdult) {
        ...HomeMedia
      }
    }
    mostPopular: Page(page: 1, perPage: 15) {
      media(sort: POPULARITY_DESC, type: $type, isAdult: $isAdult) {
        ...HomeMedia
      }
    }
    topRated: Page(page: 1, perPage: 15) {
      media(sort: SCORE_DESC, type: $type, isAdult: $isAdult) {
        ...HomeMedia
      }
    }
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
    isAdult
    externalLinks { site icon color type isDisabled }
    mediaListEntry { status }
  }
  ''';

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
    void Function(HomeData)? onCached,
  }) async {
    final settings = SettingsManager();
    final viewerId = _client.viewerId;
    final season = _seasonFor(DateTime.now());
    final next = _nextSeason(season.$1, season.$2);
    final variables = {
      'type': type,
      'isAdult': settings.showAdultContent ? null : false,
      'currentSeason': season.$1,
      'currentYear': season.$2,
      'nextSeason': next.$1,
      'nextYear': next.$2,
    };

    final result = await _diskCache.load(
      bucket: FeedCacheBucket.home,
      key: jsonEncode([
        viewerId,
        settings.defaultTitleLanguage.name,
        variables,
      ]),
      freshness: const Duration(minutes: 5),
      refresh: refresh,
      canStore: () => _client.viewerId == viewerId,
      onCached: (value) {
        if (_client.viewerId == viewerId) onCached?.call(value);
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
        return {
          'feed': await feed,
          if (recommendations != null) 'recommendations': await recommendations,
        };
      },
      decode: _decodeHome,
    );
    if (_client.viewerId != viewerId) {
      throw const AnilistException('The active account changed.');
    }
    return result;
  }

  HomeData _decodeHome(Map<String, dynamic> payload) {
    final data = payload['feed'] as Map<String, dynamic>;
    List<MediaItem> parseList(dynamic page) {
      final list = (page?['media'] as List?) ?? [];
      return list
          .whereType<Map<String, dynamic>>()
          .map(MediaItem.fromJson)
          .toList();
    }

    return HomeData(
      recommended: _decodeRecommendations(
        payload['recommendations'] as Map<String, dynamic>?,
      ),
      trending: parseList(data['trending']),
      popularThisSeason: parseList(data['popularThisSeason']),
      upcomingNextSeason: parseList(data['upcomingNextSeason']),
      mostPopular: parseList(data['mostPopular']),
      topRated: parseList(data['topRated']),
    );
  }

  List<MediaItem> _decodeRecommendations(Map<String, dynamic>? data) {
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
            if ((SettingsManager().showAdultContent || item.isAdult != true) &&
                seen.add(item.id)) {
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
