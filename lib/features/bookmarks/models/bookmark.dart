import 'package:thadam/features/home/models/home_models.dart';

class Bookmark {
  const Bookmark({required this.media, required this.savedAt});

  final MediaItem media;
  final int savedAt;

  static bool supports(MediaItem media) =>
      media.id > 0 && (media.type == 'ANIME' || media.type == 'MANGA');

  Map<String, dynamic> toJson() => {
    'id': media.id,
    'type': media.type,
    'title': media.title,
    'coverImage': media.coverImage,
    'format': ?media.format,
    'isAdult': ?media.isAdult,
    'savedAt': savedAt,
  };

  factory Bookmark.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final type = json['type'];
    if (id is! int ||
        id <= 0 ||
        id > 2147483647 ||
        (type != 'ANIME' && type != 'MANGA')) {
      throw const FormatException('Invalid anime or manga bookmark.');
    }
    final cover = json['coverImage'];
    final uri = cover is String ? Uri.tryParse(cover) : null;
    final title = json['title'];
    final savedAt = json['savedAt'];
    return Bookmark(
      media: MediaItem(
        id: id,
        type: type as String,
        title: title is String && title.trim().isNotEmpty
            ? title.trim()
            : '${type == 'ANIME' ? 'Anime' : 'Manga'} #$id',
        coverImage: uri?.scheme == 'https' && uri!.host.isNotEmpty
            ? cover as String
            : '',
        format: json['format'] is String ? json['format'] as String : null,
        isAdult: json['isAdult'] is bool ? json['isAdult'] as bool : null,
      ),
      savedAt: savedAt is int && savedAt >= 0
          ? savedAt
          : DateTime.now().millisecondsSinceEpoch,
    );
  }
}
