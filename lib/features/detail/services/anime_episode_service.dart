import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:thadam/features/detail/models/anime_episode.dart';
import 'package:thadam/features/detail/models/upcoming_anime_episode.dart';
import 'package:thadam/features/detail/services/kitsu_service.dart';

class EpisodeFetchResult {
  final List<AnimeEpisode> episodes;
  final String provider;

  const EpisodeFetchResult({required this.episodes, required this.provider});
}

class AnimeEpisodeService {
  static final AnimeEpisodeService _instance = AnimeEpisodeService._internal();
  factory AnimeEpisodeService() => _instance;
  AnimeEpisodeService._internal();

  final KitsuService _kitsu = KitsuService();
  static const _cacheLimit = 32;
  final Map<int, EpisodeFetchResult> _cache = {};

  EpisodeFetchResult _remember(int mediaId, EpisodeFetchResult result) {
    _cache.remove(mediaId);
    _cache[mediaId] = result;
    if (_cache.length > _cacheLimit) _cache.remove(_cache.keys.first);
    return result;
  }

  Future<EpisodeFetchResult> fetchEpisodes({
    required int mediaId,
    int? malId,
    required List<String> titles,
    String? format,
    int? totalEpisodes,
    List<Map<String, dynamic>> streamingEpisodes = const [],
    List<Map<String, dynamic>> airingSchedule = const [],
  }) async {
    final cached = _cache[mediaId];
    if (cached != null) return _remember(mediaId, cached);

    final streamingThumbs = <int, String>{};
    final streamingSites = <int, String>{};
    final streamingUrls = <int, String>{};
    for (var i = 0; i < streamingEpisodes.length; i++) {
      final ep = streamingEpisodes[i];
      final title = ep['title'] as String? ?? '';
      final match = RegExp(
        r'\b(?:episode|ep\.?)[\s#]*(\d+)',
        caseSensitive: false,
      ).firstMatch(title);
      final epNum = int.tryParse(match?.group(1) ?? '') ?? (i + 1);
      final thumb = ep['thumbnail'] as String?;
      final site = ep['site'] as String?;
      final url = ep['url'] as String?;
      if (thumb != null && thumb.isNotEmpty) streamingThumbs[epNum] = thumb;
      if (site != null && site.isNotEmpty) streamingSites[epNum] = site;
      if (url != null && url.isNotEmpty) streamingUrls[epNum] = url;
    }

    // 1. Try Tenrai API (Public High-Performance MAL Mirror) when malId is available
    if (malId != null && malId > 0) {
      try {
        final tenraiEpisodes = await _fetchFromTenrai(
          malId,
          streamingThumbs,
          streamingSites,
          streamingUrls,
        );
        if (tenraiEpisodes.isNotEmpty) {
          final res = EpisodeFetchResult(
            episodes: tenraiEpisodes,
            provider: 'Tenrai (MAL)',
          );
          return _remember(mediaId, res);
        }
      } catch (_) {}
    }

    // 2. Try Kitsu
    try {
      final kitsuData = await _kitsu.fetchEpisodes(
        malId: malId,
        titles: titles,
        format: format,
      );
      if (kitsuData.isNotEmpty) {
        final episodes = kitsuData.map((e) {
          final epNum = (e['mal_id'] as num?)?.toInt() ?? 1;
          final thumb = (e['thumbnail'] as String?) ?? streamingThumbs[epNum];
          return AnimeEpisode(
            number: epNum,
            title: e['title'] as String? ?? 'Episode $epNum',
            japaneseTitle: e['title_japanese'] as String?,
            description: (e['description'] ?? e['synopsis']) as String?,
            aired: e['aired'] as String?,
            duration: e['duration']?.toString(),
            score: e['score']?.toString(),
            thumbnail: thumb,
            streamUrl: streamingUrls[epNum],
            site: streamingSites[epNum],
            isFiller: e['filler'] == true,
            hasSub: true,
            hasDub: false,
          );
        }).toList();

        final res = EpisodeFetchResult(episodes: episodes, provider: 'Kitsu');
        return _remember(mediaId, res);
      }
    } catch (_) {}

    // 3. Fallback to AniList streaming episodes if available
    if (streamingEpisodes.isNotEmpty) {
      final episodes = List.generate(streamingEpisodes.length, (index) {
        final ep = streamingEpisodes[index];
        final title = ep['title'] as String? ?? 'Episode ${index + 1}';
        final match = RegExp(
          r'\b(?:episode|ep\.?)[\s#]*(\d+)',
          caseSensitive: false,
        ).firstMatch(title);
        final epNum = int.tryParse(match?.group(1) ?? '') ?? (index + 1);
        return AnimeEpisode(
          number: epNum,
          title: title,
          thumbnail: ep['thumbnail'] as String?,
          streamUrl: ep['url'] as String?,
          site: ep['site'] as String?,
          hasSub: true,
          hasDub: false,
        );
      });

      final res = EpisodeFetchResult(episodes: episodes, provider: 'AniList');
      return _remember(mediaId, res);
    }

    // 4. Synthesize from totalEpisodes and airingSchedule
    final count =
        totalEpisodes ??
        (airingSchedule.isNotEmpty ? airingSchedule.length : 0);
    if (count > 0) {
      final scheduleMap = <int, Map<String, dynamic>>{};
      for (final node in airingSchedule) {
        final ep = (node['episode'] as num?)?.toInt();
        if (ep != null) scheduleMap[ep] = node;
      }

      final episodes = List.generate(count, (index) {
        final epNum = index + 1;
        final schedule = scheduleMap[epNum];
        String? aired;
        DateTime? airDateTime;
        if (schedule != null && schedule['airingAt'] != null) {
          final epoch = (schedule['airingAt'] as num).toInt();
          airDateTime = DateTime.fromMillisecondsSinceEpoch(epoch * 1000);
          aired =
              '${airDateTime.year}-${airDateTime.month.toString().padLeft(2, '0')}-${airDateTime.day.toString().padLeft(2, '0')}';
        }
        return AnimeEpisode(
          number: epNum,
          title: 'Episode $epNum',
          aired: aired,
          airDateTime: airDateTime,
          thumbnail: streamingThumbs[epNum],
          streamUrl: streamingUrls[epNum],
          site: streamingSites[epNum],
          hasSub: true,
          hasDub: false,
        );
      });

      final res = EpisodeFetchResult(episodes: episodes, provider: 'AniList');
      return _remember(mediaId, res);
    }

    return const EpisodeFetchResult(episodes: [], provider: 'None');
  }

  Future<List<AnimeEpisode>> _fetchFromTenrai(
    int malId,
    Map<int, String> streamingThumbs,
    Map<int, String> streamingSites,
    Map<int, String> streamingUrls,
  ) async {
    final episodes = <AnimeEpisode>[];
    var page = 1;
    var hasNextPage = true;

    while (hasNextPage && page <= 5) {
      final uri = Uri.parse(
        'https://api.tenrai.org/v1/anime/$malId/episodes?page=$page',
      );
      final res = await http.get(uri).timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) break;

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final list = (data['data'] as List? ?? [])
          .whereType<Map<String, dynamic>>()
          .toList();
      if (list.isEmpty) break;

      for (final item in list) {
        final epNum =
            (item['mal_id'] as num?)?.toInt() ?? (episodes.length + 1);
        final airedStr = item['aired']?.toString();
        DateTime? airDt;
        if (airedStr != null && airedStr.isNotEmpty) {
          airDt = DateTime.tryParse(airedStr);
        }

        episodes.add(
          AnimeEpisode(
            number: epNum,
            title: item['title'] as String? ?? 'Episode $epNum',
            japaneseTitle:
                item['title_japanese'] as String? ??
                item['title_romanji'] as String?,
            aired: airedStr != null && airedStr.length >= 10
                ? airedStr.substring(0, 10)
                : airedStr,
            airDateTime: airDt,
            score: (item['score'] as num?)?.toStringAsFixed(1),
            thumbnail: streamingThumbs[epNum],
            streamUrl: streamingUrls[epNum] ?? item['url']?.toString(),
            site: streamingSites[epNum],
            isFiller: item['filler'] == true,
            hasSub: true,
            hasDub: false,
          ),
        );
      }

      final pagination = data['pagination'] as Map<String, dynamic>?;
      hasNextPage = pagination?['has_next_page'] == true;
      page++;
      if (hasNextPage) {
        // Small delay to respect Tenrai public rate limits
        await Future.delayed(const Duration(milliseconds: 250));
      }
    }

    return episodes;
  }

  UpcomingAnimeEpisode? getUpcomingEpisode({
    required int mediaId,
    required String seriesTitle,
    Map<String, dynamic>? nextAiringEpisode,
  }) {
    if (nextAiringEpisode == null) return null;
    final epNum = (nextAiringEpisode['episode'] as num?)?.toInt() ?? 1;
    final airingAtEpoch = (nextAiringEpisode['airingAt'] as num?)?.toInt() ?? 0;
    final timeUntil =
        (nextAiringEpisode['timeUntilAiring'] as num?)?.toInt() ?? 0;
    final airDt = DateTime.fromMillisecondsSinceEpoch(airingAtEpoch * 1000);

    return UpcomingAnimeEpisode(
      mediaId: mediaId,
      seriesTitle: seriesTitle,
      episodeNumber: epNum,
      airingAt: airDt,
      timeUntilAiring: timeUntil,
      releaseType: 'sub',
    );
  }
}
