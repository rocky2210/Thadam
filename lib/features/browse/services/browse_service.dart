import 'dart:convert';

import 'package:thadam/core/cache/feed_disk_cache.dart';

import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/core/network/anilist_client.dart';
import 'package:thadam/features/home/models/home_models.dart';
import 'package:thadam/features/browse/models/browse_models.dart';

class BrowseService {
  final AnilistClient _client;
  final FeedDiskCache _diskCache;
  static const pageSize = 25;
  static const _cacheLimit = 40;
  static const _cacheLifetime = Duration(minutes: 10);
  final _pages = <(String, int), (DateTime, BrowseResult)>{};
  final _pending = <(String, int), Future<BrowseResult>>{};

  BrowseService({
    required AnilistClient client,
    required FeedDiskCache diskCache,
  }) : _client = client,
       _diskCache = diskCache;

  static const String _query = r'''
  query Browse(
    $page: Int,
    $perPage: Int,
    $type: MediaType,
    $search: String,
    $genres: [String],
    $tags: [String],
    $year: Int,
    $startYear: String,
    $startAfter: FuzzyDateInt,
    $startBefore: FuzzyDateInt,
    $season: MediaSeason,
    $status: MediaStatus,
    $format: MediaFormat,
    $sort: [MediaSort],
    $isAdult: Boolean
  ) {
    Page(page: $page, perPage: $perPage) {
      pageInfo {
        total
        currentPage
        lastPage
        hasNextPage
      }
      media(
        type: $type,
        search: $search,
        genre_in: $genres,
        tag_in: $tags,
        seasonYear: $year,
        startDate_like: $startYear,
        startDate_greater: $startAfter,
        startDate_lesser: $startBefore,
        season: $season,
        status: $status,
        format: $format,
        sort: $sort,
        isAdult: $isAdult
      ) {
        id
        title { romaji english native }
        coverImage { large medium }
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
  ''';

  static const String _genresQuery = r'''
  query Genres {
    GenreCollection
  }
  ''';

  static int _fuzzyDate(DateTime date) =>
      date.year * 10000 + date.month * 100 + date.day;

  Future<BrowseResult> fetchMedia(
    BrowseFilter filter, {
    int page = 1,
    bool refresh = false,
    void Function(BrowseResult)? onCached,
  }) async {
    final variables = <String, dynamic>{
      'tags': filter.tags.isEmpty ? null : (filter.tags.toList()..sort()),
      'perPage': pageSize,
      'type': filter.type,
      'isAdult': filter.isAdult ? null : false,
      'sort': [filter.sort],
    };

    if (filter.search != null && filter.search!.trim().isNotEmpty) {
      variables['search'] = filter.search!.trim();
    }
    if (filter.genres.isNotEmpty) {
      variables['genres'] = filter.genres.toList()..sort();
    }
    final season = filter.season;
    if (filter.year case final year?) {
      final quarterStart = switch (season) {
        'WINTER' => 1,
        'SPRING' => 4,
        'SUMMER' => 7,
        'FALL' => 10,
        _ => null,
      };
      if (filter.type == 'ANIME' && season != null) {
        variables['year'] = year;
      } else if (filter.type == 'MANGA' && quarterStart != null) {
        variables['startAfter'] = _fuzzyDate(DateTime(year, quarterStart, 0));
        variables['startBefore'] = _fuzzyDate(DateTime(year, quarterStart + 3));
      } else {
        variables['startYear'] = '$year%';
      }
    }
    if (filter.type == 'ANIME' && season != null) {
      variables['season'] = season;
    }
    if (filter.status != null) {
      variables['status'] = filter.status;
    }
    if (filter.format != null) {
      variables['format'] = filter.format;
    }

    final titleLanguage = SettingsManager().defaultTitleLanguage;
    final viewerId = _client.viewerId;
    final queryKey = jsonEncode([viewerId, titleLanguage.name, variables]);
    final key = (queryKey, page);
    if (refresh) {
      _pages.removeWhere((key, _) => key.$1 == queryKey);
      _pending.removeWhere((key, _) => key.$1 == queryKey);
    }

    final cached = _pages.remove(key);
    if (cached != null &&
        DateTime.now().difference(cached.$1) < _cacheLifetime) {
      _pages[key] = cached;
      return cached.$2;
    }
    final pending = _pending[key];
    if (pending != null) return pending;

    late final Future<BrowseResult> request;
    request = _diskCache.load(
      bucket: FeedCacheBucket.browse,
      key: queryKey,
      page: page,
      freshness: _cacheLifetime,
      refresh: refresh,
      replacePages: page == 1,
      onCached: (value) {
        if (_client.viewerId == viewerId) onCached?.call(value);
      },
      canStore: () =>
          _client.viewerId == viewerId && identical(_pending[key], request),
      fetch: () async {
        if (_client.viewerId != viewerId) {
          throw const AnilistException('The active account changed.');
        }
        final response = await _client.query(
          _query,
          variables: {...variables, 'page': page},
        );
        if (page == 1 && identical(_pending[key], request)) {
          _pages.removeWhere((entry, _) => entry.$1 == queryKey);
          _pending.removeWhere(
            (entry, _) => entry.$1 == queryKey && entry.$2 != page,
          );
        }
        return response;
      },
      decode: _decodePage,
    );
    _pending[key] = request;
    try {
      final result = await request;
      if (_client.viewerId != viewerId) {
        throw const AnilistException('The active account changed.');
      }
      if (identical(_pending[key], request) &&
          SettingsManager().defaultTitleLanguage == titleLanguage) {
        _pages[key] = (DateTime.now(), result);
        if (_pages.length > _cacheLimit) _pages.remove(_pages.keys.first);
      }
      return result;
    } finally {
      if (identical(_pending[key], request)) _pending.remove(key);
    }
  }

  BrowseResult _decodePage(Map<String, dynamic> data) {
    final pageData = data['Page'] as Map<String, dynamic>? ?? {};
    final pageInfo = PageInfo.fromJson(
      pageData['pageInfo'] as Map<String, dynamic>? ?? {},
    );
    final rawMedia = (pageData['media'] as List?) ?? [];
    final items = rawMedia
        .whereType<Map<String, dynamic>>()
        .map(MediaItem.fromJson)
        .toList();

    return BrowseResult(items: List.unmodifiable(items), pageInfo: pageInfo);
  }

  Future<List<String>>? _genres;
  Future<List<String>> fetchGenres() => _genres ??= _loadGenres();

  Future<List<String>> _loadGenres() async {
    try {
      final data = await _client.query(_genresQuery);
      final list = data['GenreCollection'] as List?;
      return list == null
          ? _fallbackGenres
          : List.unmodifiable(list.whereType<String>());
    } catch (_) {
      _genres = null;
      return _fallbackGenres;
    }
  }

  static const List<String> _fallbackGenres = [
    'Action',
    'Adventure',
    'Comedy',
    'Drama',
    'Ecchi',
    'Fantasy',
    'Hentai',
    'Horror',
    'Mahou Shoujo',
    'Mecha',
    'Music',
    'Mystery',
    'Psychological',
    'Romance',
    'Sci-Fi',
    'Slice of Life',
    'Sports',
    'Supernatural',
    'Thriller',
  ];
}
