import 'package:thadam/core/settings/settings_enums.dart';
import 'package:thadam/core/settings/settings_manager.dart';

class MediaListEntry {
  final String? mediaStatus;
  final bool isPrivate;
  final bool? isAdult;
  final int id;
  final int mediaId;
  final String
  status; // CURRENT, PLANNING, COMPLETED, DROPPED, PAUSED, REPEATING
  final double score;
  final int progress;
  final int progressVolumes;
  final int repeat;
  final int updatedAt;
  final int? completedAt;
  final String title;
  final String coverImage;
  final String? bannerImage;
  final String type; // ANIME | MANGA
  final int? episodes;
  final int? chapters;
  final int? volumes;
  final int? releaseYear;
  final NextAiringEpisode? nextAiringEpisode;

  const MediaListEntry({
    this.mediaStatus,
    this.isPrivate = false,
    this.isAdult,
    required this.id,
    required this.mediaId,
    required this.status,
    required this.score,
    required this.progress,
    required this.progressVolumes,
    required this.repeat,
    this.updatedAt = 0,
    this.completedAt,
    required this.title,
    required this.coverImage,
    this.bannerImage,
    required this.type,
    this.episodes,
    this.chapters,
    this.volumes,
    this.releaseYear,
    this.nextAiringEpisode,
  });

  factory MediaListEntry.fromJson(Map<String, dynamic> json) {
    final media = json['media'] as Map<String, dynamic>? ?? {};
    final titles = media['title'] as Map<String, dynamic>? ?? {};
    final cover = media['coverImage'] as Map<String, dynamic>? ?? {};
    final airingJson = media['nextAiringEpisode'] as Map<String, dynamic>?;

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

    return MediaListEntry(
      mediaStatus: media['status'] as String?,
      isPrivate: json['private'] == true,
      isAdult: media['isAdult'] as bool?,
      id: json['id'] as int? ?? 0,
      mediaId: media['id'] as int? ?? 0,
      status: json['status'] as String? ?? 'CURRENT',
      score: (json['score'] as num?)?.toDouble() ?? 0.0,
      progress: json['progress'] as int? ?? 0,
      progressVolumes: json['progressVolumes'] as int? ?? 0,
      repeat: json['repeat'] as int? ?? 0,
      updatedAt: json['updatedAt'] as int? ?? 0,
      completedAt: json['completedAt']?['year'] as int?,
      title: pickTitle(),
      coverImage: (cover['large'] ?? cover['medium'] ?? '') as String,
      bannerImage: media['bannerImage'] as String?,
      type: media['type'] as String? ?? 'ANIME',
      episodes: media['episodes'] as int?,
      chapters: media['chapters'] as int?,
      volumes: media['volumes'] as int?,
      releaseYear: media['startDate']?['year'] as int?,
      nextAiringEpisode: airingJson != null
          ? NextAiringEpisode.fromJson(airingJson)
          : null,
    );
  }

  MediaListEntry copyWith({
    int? progress,
    String? status,
    int? updatedAt,
    Map<String, dynamic>? saved,
  }) => MediaListEntry(
    mediaStatus: mediaStatus,
    isPrivate: saved?['private'] as bool? ?? isPrivate,
    isAdult: isAdult,
    id: id,
    mediaId: mediaId,
    status: saved?['status'] as String? ?? status ?? this.status,
    score: (saved?['score'] as num?)?.toDouble() ?? score,
    progress: saved?['progress'] as int? ?? progress ?? this.progress,
    progressVolumes: saved?['progressVolumes'] as int? ?? progressVolumes,
    repeat: saved?['repeat'] as int? ?? repeat,
    updatedAt: saved?['updatedAt'] as int? ?? updatedAt ?? this.updatedAt,
    completedAt: saved?.containsKey('completedAt') == true
        ? (saved!['completedAt']?['year'] as int?)
        : completedAt,
    title: title,
    coverImage: coverImage,
    bannerImage: bannerImage,
    type: type,
    episodes: episodes,
    chapters: chapters,
    volumes: volumes,
    releaseYear: releaseYear,
    nextAiringEpisode: nextAiringEpisode,
  );
}

class NextAiringEpisode {
  final int episode;
  final int? airingAt;
  final int _fallbackTimeUntilAiring;

  const NextAiringEpisode({
    required this.episode,
    required int timeUntilAiring,
    this.airingAt,
  }) : _fallbackTimeUntilAiring = timeUntilAiring;

  int get timeUntilAiring => airingAt == null
      ? _fallbackTimeUntilAiring
      : airingAt! - DateTime.now().millisecondsSinceEpoch ~/ 1000;

  bool get hasAired => airingAt != null && timeUntilAiring <= 0;

  factory NextAiringEpisode.fromJson(Map<String, dynamic> json) {
    return NextAiringEpisode(
      episode: json['episode'] as int? ?? 0,
      timeUntilAiring: json['timeUntilAiring'] as int? ?? 0,
      airingAt: json['airingAt'] as int?,
    );
  }

  String get humanReadable {
    final remaining = timeUntilAiring;
    if (episode <= 0 || remaining <= 0) return '';
    if (remaining < 60) return 'Ep $episode: <1m';
    final days = remaining ~/ 86400;
    final hours = (remaining % 86400) ~/ 3600;
    final minutes = (remaining % 3600) ~/ 60;
    final duration = [
      if (days > 0) '${days}d',
      if (hours > 0 || days > 0) '${hours}h',
      '${minutes}m',
    ].join(' ');
    return 'Ep $episode: $duration';
  }
}

class MediaList {
  final String name;
  final String status;
  final List<MediaListEntry> entries;
  final bool isCustomList;

  const MediaList({
    required this.name,
    required this.status,
    required this.entries,
    this.isCustomList = false,
  });

  factory MediaList.fromJson(Map<String, dynamic> json) {
    final rawEntries = json['entries'] as List? ?? [];
    return MediaList(
      name: json['name'] as String? ?? '',
      status: json['status'] as String? ?? '',
      isCustomList: json['isCustomList'] == true,
      entries: rawEntries
          .whereType<Map<String, dynamic>>()
          .map(MediaListEntry.fromJson)
          .toList(),
    );
  }
}

class MediaListCollection {
  final List<MediaList> lists;

  const MediaListCollection({required this.lists});

  factory MediaListCollection.fromJson(Map<String, dynamic> json) {
    final rawLists = json['lists'] as List? ?? [];
    return MediaListCollection(
      lists: rawLists
          .whereType<Map<String, dynamic>>()
          .map(MediaList.fromJson)
          .toList(),
    );
  }

  List<MediaList> get customLists =>
      lists.where((list) => list.isCustomList).toList();

  List<MediaListEntry> entriesForStatus(String status) {
    final unique = <int, MediaListEntry>{};
    for (final list in lists) {
      for (final entry in list.entries) {
        unique[entry.mediaId] = entry;
      }
    }
    return unique.values
        .where(
          (entry) =>
              status.toUpperCase() == 'ALL' ||
              entry.status.toUpperCase() == status.toUpperCase(),
        )
        .toList();
  }
}
