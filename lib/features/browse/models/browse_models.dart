import 'package:thadam/features/home/models/home_models.dart';

class BrowseFilter {
  String type; // ANIME or MANGA
  String? search;
  List<String> genres;
  List<String> tags;
  int? year;
  String? season; // WINTER, SPRING, SUMMER, FALL
  String? status; // FINISHED, RELEASING, NOT_YET_RELEASED, CANCELLED, HIATUS
  String?
  format; // TV, TV_SHORT, MOVIE, SPECIAL, OVA, ONA, MUSIC, MANGA, NOVEL, ONE_SHOT
  String
  sort; // POPULARITY_DESC, TRENDING_DESC, SCORE_DESC, FAVOURITES_DESC, START_DATE_DESC
  bool isAdult;

  BrowseFilter({
    this.type = 'ANIME',
    this.search,
    List<String>? genres,
    List<String>? tags,
    this.year,
    this.season,
    this.status,
    this.format,
    this.sort = 'POPULARITY_DESC',
    this.isAdult = false,
  }) : genres = genres ?? [],
       tags = tags ?? [];

  BrowseFilter copyWith({
    String? type,
    String? search,
    List<String>? genres,
    List<String>? tags,
    int? year,
    String? season,
    String? status,
    String? format,
    String? sort,
    bool? isAdult,
  }) {
    return BrowseFilter(
      type: type ?? this.type,
      search: search ?? this.search,
      genres: genres ?? List.from(this.genres),
      tags: tags ?? List.from(this.tags),
      year: year ?? this.year,
      season: season ?? this.season,
      status: status ?? this.status,
      format: format ?? this.format,
      sort: sort ?? this.sort,
      isAdult: isAdult ?? this.isAdult,
    );
  }
}

class PageInfo {
  final int? total;
  final int currentPage;
  final int? lastPage;
  final bool hasNextPage;

  const PageInfo({
    this.total,
    required this.currentPage,
    this.lastPage,
    required this.hasNextPage,
  });

  factory PageInfo.fromJson(Map<String, dynamic> json) {
    return PageInfo(
      total: json['total'] as int?,
      currentPage: json['currentPage'] as int? ?? 1,
      lastPage: json['lastPage'] as int?,
      hasNextPage: json['hasNextPage'] as bool? ?? false,
    );
  }
}

class BrowseResult {
  final List<MediaItem> items;
  final PageInfo pageInfo;

  const BrowseResult({required this.items, required this.pageInfo});
}
