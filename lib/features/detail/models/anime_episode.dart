class AnimeEpisode {
  final int number;
  final String title;
  final String? japaneseTitle;
  final String? description;
  final String? aired;
  final DateTime? airDateTime;
  final String? duration;
  final String? score;
  final String? thumbnail;
  final String? streamUrl;
  final String? site;
  final bool isFiller;
  final bool hasSub;
  final bool hasDub;

  const AnimeEpisode({
    required this.number,
    required this.title,
    this.japaneseTitle,
    this.description,
    this.aired,
    this.airDateTime,
    this.duration,
    this.score,
    this.thumbnail,
    this.streamUrl,
    this.site,
    this.isFiller = false,
    this.hasSub = true,
    this.hasDub = false,
  });

  factory AnimeEpisode.fromJson(Map<String, dynamic> json) {
    DateTime? dt;
    final airedStr = json['aired']?.toString() ?? json['airDate']?.toString();
    if (airedStr != null && airedStr.isNotEmpty) {
      dt = DateTime.tryParse(airedStr);
    }

    final numVal = json['mal_id'] ?? json['number'] ?? json['episode'];
    final epNum = switch (numVal) {
      int val => val,
      num val => val.toInt(),
      String val => int.tryParse(val) ?? 1,
      _ => 1,
    };

    return AnimeEpisode(
      number: epNum,
      title: json['title']?.toString() ?? 'Episode $epNum',
      japaneseTitle:
          json['title_japanese']?.toString() ??
          json['japaneseTitle']?.toString(),
      description:
          json['description']?.toString() ?? json['synopsis']?.toString(),
      aired: airedStr,
      airDateTime: dt,
      duration: json['duration']?.toString(),
      score: json['score']?.toString(),
      thumbnail: json['thumbnail']?.toString() ?? json['image']?.toString(),
      streamUrl: json['url']?.toString() ?? json['streamUrl']?.toString(),
      site: json['site']?.toString(),
      isFiller: json['filler'] == true || json['isFiller'] == true,
      hasSub: json['hasSub'] as bool? ?? true,
      hasDub: json['hasDub'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
    'mal_id': number,
    'number': number,
    'title': title,
    'title_japanese': japaneseTitle,
    'description': description,
    'aired': aired,
    'airDateTime': airDateTime?.toIso8601String(),
    'duration': duration,
    'score': score,
    'thumbnail': thumbnail,
    'url': streamUrl,
    'site': site,
    'filler': isFiller,
    'hasSub': hasSub,
    'hasDub': hasDub,
  };
}
