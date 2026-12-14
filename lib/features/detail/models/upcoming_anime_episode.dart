class UpcomingAnimeEpisode {
  final int mediaId;
  final String seriesTitle;
  final int episodeNumber;
  final DateTime airingAt;
  final int timeUntilAiring;
  final String releaseType; // 'sub' or 'dub'

  const UpcomingAnimeEpisode({
    required this.mediaId,
    required this.seriesTitle,
    required this.episodeNumber,
    required this.airingAt,
    required this.timeUntilAiring,
    this.releaseType = 'sub',
  });

  factory UpcomingAnimeEpisode.fromJson(Map<String, dynamic> json) {
    return UpcomingAnimeEpisode(
      mediaId: json['mediaId'] as int? ?? 0,
      seriesTitle: json['seriesTitle'] as String? ?? '',
      episodeNumber: json['episodeNumber'] as int? ?? 1,
      airingAt: DateTime.parse(json['airingAt'] as String),
      timeUntilAiring: json['timeUntilAiring'] as int? ?? 0,
      releaseType: json['releaseType'] as String? ?? 'sub',
    );
  }

  Map<String, dynamic> toJson() => {
    'mediaId': mediaId,
    'seriesTitle': seriesTitle,
    'episodeNumber': episodeNumber,
    'airingAt': airingAt.toIso8601String(),
    'timeUntilAiring': timeUntilAiring,
    'releaseType': releaseType,
  };
}
