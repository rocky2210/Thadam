part of 'client.dart';

typedef Json = Map<String, dynamic>;
typedef EpisodeKey = (int, int);
int? integer(dynamic value) => int.tryParse('$value');
Iterable<Json> rows(dynamic value) =>
    value is List ? value.whereType<Json>() : const <Json>[];

enum Kind {
  movies('Movies', 'movie', 'movies'),
  tv('TV series', 'tv', 'shows'),
  anime('Anime', 'anime', 'anime');

  const Kind(this.label, this.slug, this.bucket);
  final String label, slug, bucket;
  List<String> get statuses => [
    if (this != movies) 'watching',
    'plantowatch',
    'completed',
    if (this != movies) 'hold',
    'dropped',
  ];
}

const statusLabels = {
  'watching': 'Watching',
  'plantowatch': 'Plan to watch',
  'completed': 'Completed',
  'hold': 'On hold',
  'dropped': 'Dropped',
  'all': 'All',
};
const statusKeys = {
  'watching': 'CURRENT',
  'plantowatch': 'PLANNING',
  'completed': 'COMPLETED',
  'hold': 'PAUSED',
  'dropped': 'DROPPED',
  'all': 'ALL',
};

class TitleData {
  TitleData(this.kind, this.raw);
  final Kind kind;
  final Json raw;
  Uri get simklUrl {
    final slug = raw['ids']?['slug']?.toString().trim() ?? '';
    return Uri(
      scheme: 'https',
      host: 'simkl.com',
      pathSegments: [kind.name, '$id', if (slug.isNotEmpty) slug],
    );
  }

  int get id =>
      integer(
        raw['ids']?['simkl'] ?? raw['ids']?['simkl_id'] ?? raw['simkl_id'],
      ) ??
      0;
  String get title {
    final preferred = switch (SettingsManager().defaultTitleLanguage) {
      TitleLanguage.english => raw['title_en'] ?? raw['en_title'],
      TitleLanguage.romaji => raw['title_romaji'],
      TitleLanguage.native => rows(
        raw['alt_titles'],
      ).where((v) => v['type'] == 'original').firstOrNull?['name'],
    };
    return preferred ?? raw['title'] ?? raw['title_en'] ?? 'Untitled';
  }

  String get year => raw['year']?.toString() ?? '';
  String get overview => raw['overview'] ?? raw['description'] ?? '';
  List<String> get genres =>
      (raw['genres'] as List?)?.whereType<String>().toList() ?? [];
  DateTime? get release =>
      DateTime.tryParse('${raw['released'] ?? raw['date']}');
  DateTime? get calendarDate {
    final date = DateTime.tryParse("${raw['date']}");
    return raw['has_time'] == false ? date : date?.toLocal();
  }

  String image(String field) {
    final value = raw[field]?.toString() ?? '';
    if (value.isEmpty || value.startsWith('https://')) return value;
    return 'https://wsrv.nl/?url=https://simkl.in/${field == 'poster' ? 'posters' : 'fanart'}/${value}_${field == 'poster' ? 'm' : 'w'}.webp&q=90';
  }

  double? get score {
    final rating = double.tryParse("${raw['ratings']?['simkl']?['rating']}");
    return rating == null ? null : rating * 10;
  }

  MediaItem get media => MediaItem(
    id: id,
    title: title,
    coverImage: image('poster'),
    bannerImage: image('fanart').isEmpty ? null : image('fanart'),
    format: kind == Kind.movies
        ? 'MOVIE'
        : kind == Kind.tv
        ? 'TV'
        : (raw['anime_type'] ?? raw['type'] ?? 'Anime')
              .toString()
              .toUpperCase(),
    episodes: integer(
      raw['ep_count'] ?? raw['total_episodes'] ?? raw['total_episodes_count'],
    ),
    isAdult:
        raw['adult'] == true ||
        raw['is_adult'] == true ||
        genres.any((g) => ['hentai', 'erotica'].contains(g.toLowerCase())),
    averageScore: score,
  );
}

class Episode {
  final Json raw;
  Episode(Json row)
    : raw = row,
      key = (integer(row['season']) ?? 1, integer(row['episode']) ?? 0),
      title = row['title'] ?? '',
      date = DateTime.tryParse("${row['date']}"),
      aired = row['aired'] as bool?;
  final EpisodeKey key;
  final String title;
  final DateTime? date;
  final bool? aired;
  bool get available => aired ?? !(date?.isAfter(DateTime.now()) ?? false);
}

class Entry {
  Entry(Kind kind, this.raw)
    : title = TitleData(kind, {
        ...raw['movie'] ?? raw['show'] ?? raw['anime'] ?? {},
        if (raw['genres'] is List) 'genres': raw['genres'],
        'total_episodes_count': raw['total_episodes_count'],
      });
  final Json raw;
  final TitleData title;
  String get status => raw['status'];
  int get rating => integer(raw['user_rating']) ?? 0;
  late final watched = <EpisodeKey>{
    for (final season in rows(raw['seasons']))
      for (final ep in rows(season['episodes']))
        (integer(season['number']) ?? 1, integer(ep['number']) ?? 0),
  };
  Episode? nextEpisode(List<Episode> episodes) {
    final remaining = episodes.where(
      (e) => e.available && !watched.contains(e.key),
    );
    // Prefer Simkl's next episode when a show was watched out of order.
    final hint = RegExp(
      r'^(?:S(\d+))?E(\d+)$',
      caseSensitive: false,
    ).firstMatch(raw['next_to_watch']?.toString() ?? '');
    if (hint != null) {
      final key = (integer(hint[1]) ?? 1, integer(hint[2])!);
      final next = remaining.where((e) => e.key == key).firstOrNull;
      if (next != null) return next;
    }
    // Incomplete history must not restart a series at episode one.
    if (count > watched.length) return null;
    return remaining.firstOrNull;
  }

  String? get seasonProgress {
    if (title.kind != Kind.tv) return null;
    final last = watched.where((k) => k.$1 > 0).fold<EpisodeKey>((
      0,
      0,
    ), (a, b) => b.$1 > a.$1 || (b.$1 == a.$1 && b.$2 > a.$2) ? b : a);
    return last.$1 == 0 ? null : 'S${last.$1}E${last.$2}';
  }

  int get count => integer(raw['watched_episodes_count']) ?? watched.length;
}
