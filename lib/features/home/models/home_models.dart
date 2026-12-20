import 'package:thadam/features/streaming/models/streaming_service.dart';
import 'package:thadam/core/settings/settings_enums.dart';
import 'package:thadam/core/settings/settings_manager.dart';

// Models for home screen data.

class MediaItem {
  final int id;
  final String title;
  final String coverImage;
  final String? bannerImage;
  final String? type; // ANIME | MANGA
  final String? status;
  final String? format;
  final int? episodes;
  final int? chapters;
  final double? averageScore;
  final bool? isAdult;
  final String? userStatus;
  final List<StreamingService> streamingServices;

  const MediaItem({
    required this.id,
    required this.title,
    required this.coverImage,
    this.bannerImage,
    this.type,
    this.status,
    this.format,
    this.episodes,
    this.chapters,
    this.averageScore,
    this.isAdult,
    this.userStatus,
    this.streamingServices = const [],
  });

  factory MediaItem.fromJson(Map<String, dynamic> json) {
    final titles = json['title'] as Map<String, dynamic>? ?? {};
    String pickTitle() {
      final lang = SettingsManager().defaultTitleLanguage;
      final romaji = titles['romaji'] as String?;
      final english = titles['english'] as String?;
      final native = titles['native'] as String?;
      return switch (lang) {
        TitleLanguage.english => english ?? romaji ?? native ?? 'Unknown',
        TitleLanguage.native => native ?? romaji ?? english ?? 'Unknown',
        TitleLanguage.romaji => romaji ?? english ?? native ?? 'Unknown',
      };
    }

    return MediaItem(
      id: json['id'] as int,
      title: pickTitle(),
      coverImage: ((json['coverImage'] as Map?))?['large'] as String? ?? '',
      bannerImage: json['bannerImage'] as String?,
      type: json['type'] as String?,
      status: json['status'] as String?,
      format: json['format'] as String?,
      episodes: json['episodes'] as int?,
      chapters: json['chapters'] as int?,
      averageScore: (json['averageScore'] as num?)?.toDouble(),
      isAdult: json['isAdult'] as bool?,
      streamingServices: json['type'] == 'ANIME'
          ? StreamingService.fromLinks(json['externalLinks'])
          : const [],
      userStatus: (json['mediaListEntry'] as Map?)?['status'] as String?,
    );
  }
}

class HomeData {
  final List<MediaItem> recommended;
  final List<MediaItem> trending;
  final List<MediaItem> popularThisSeason;
  final List<MediaItem> upcomingNextSeason;
  final List<MediaItem> mostPopular;
  final List<MediaItem> topRated;

  const HomeData({
    required this.recommended,
    required this.trending,
    required this.popularThisSeason,
    required this.upcomingNextSeason,
    required this.mostPopular,
    required this.topRated,
  });

  bool get hasTitles =>
      recommended.isNotEmpty ||
      trending.isNotEmpty ||
      popularThisSeason.isNotEmpty ||
      upcomingNextSeason.isNotEmpty ||
      mostPopular.isNotEmpty ||
      topRated.isNotEmpty;

  HomeData filter(bool Function(bool? isAdult) allowsMedia) {
    List<MediaItem> visible(List<MediaItem> items) =>
        items.where((item) => allowsMedia(item.isAdult)).toList();

    return HomeData(
      recommended: visible(recommended),
      trending: visible(trending),
      popularThisSeason: visible(popularThisSeason),
      upcomingNextSeason: visible(upcomingNextSeason),
      mostPopular: visible(mostPopular),
      topRated: visible(topRated),
    );
  }
}
