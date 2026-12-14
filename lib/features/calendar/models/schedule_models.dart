import 'package:thadam/features/home/models/home_models.dart';

class AiringScheduleItem {
  final int id;
  final int airingAt;
  final int episode;
  final MediaItem media;
  final List<String> genres;
  final int? entryId;
  final int? progress;

  const AiringScheduleItem({
    required this.id,
    required this.airingAt,
    required this.episode,
    required this.media,
    required this.genres,
    this.entryId,
    this.progress,
  });

  factory AiringScheduleItem.fromJson(Map<String, dynamic> json) {
    final rawMedia = json['media'] as Map<String, dynamic>;
    final entry = rawMedia['mediaListEntry'] as Map<String, dynamic>?;
    return AiringScheduleItem(
      id: json['id'] as int,
      airingAt: json['airingAt'] as int,
      episode: json['episode'] as int,
      media: MediaItem.fromJson(rawMedia),
      genres: (rawMedia['genres'] as List? ?? const [])
          .whereType<String>()
          .toList(),
      entryId: entry?['id'] as int?,
      progress: entry?['progress'] as int?,
    );
  }

  DateTime get airDateTime =>
      DateTime.fromMillisecondsSinceEpoch(airingAt * 1000);

  String relativeTime(DateTime now) {
    final remaining = airDateTime.difference(now);
    final elapsed = remaining.abs();
    if (elapsed.inMinutes == 0) {
      return remaining.isNegative ? 'Just aired' : 'Airing soon';
    }
    final amount = switch (elapsed) {
      Duration(inDays: final days) when days > 0 => '${days}d',
      Duration(inHours: final hours) when hours > 0 =>
        elapsed.inMinutes % 60 == 0
            ? '${hours}h'
            : '${hours}h ${elapsed.inMinutes % 60}m',
      _ => '${elapsed.inMinutes}m',
    };
    return remaining.isNegative ? '$amount ago' : 'in $amount';
  }
}
