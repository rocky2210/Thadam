import 'profile_favorites.dart';

class UserProfile {
  final int episodesWatched;
  final int volumesRead;
  final double? mangaMeanScore;
  final String? about;
  final int id;
  final String name;
  final String? avatarUrl;
  final String? bannerUrl;
  final int animeCount;
  final int mangaCount;
  final int minutesWatched;
  final int chaptersRead;
  final double? meanScore;
  final double? animeScoreDeviation;
  final double? mangaScoreDeviation;
  final Map<ProfileFavoriteCategory, ProfileFavoritesPage> favorites;

  const UserProfile({
    this.episodesWatched = 0,
    this.volumesRead = 0,
    this.mangaMeanScore,
    this.about,
    required this.id,
    required this.name,
    this.avatarUrl,
    this.bannerUrl,
    required this.animeCount,
    required this.mangaCount,
    required this.minutesWatched,
    required this.chaptersRead,
    this.meanScore,
    this.animeScoreDeviation,
    this.mangaScoreDeviation,
    this.favorites = const {},
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final avatar = json['avatar'] as Map<String, dynamic>? ?? {};
    final stats = json['statistics'] as Map<String, dynamic>? ?? {};
    final animeStats = stats['anime'] as Map<String, dynamic>? ?? {};
    final mangaStats = stats['manga'] as Map<String, dynamic>? ?? {};
    final favorites = json['favourites'] as Map<String, dynamic>?;

    return UserProfile(
      episodesWatched: animeStats['episodesWatched'] as int? ?? 0,
      volumesRead: mangaStats['volumesRead'] as int? ?? 0,
      mangaMeanScore: (mangaStats['meanScore'] as num?)?.toDouble(),
      about: json['about'] as String?,
      id: json['id'] as int? ?? 0,
      name: json['name'] as String? ?? 'AniList User',
      avatarUrl: (avatar['large'] ?? avatar['medium']) as String?,
      bannerUrl: json['bannerImage'] as String?,
      animeCount: animeStats['count'] as int? ?? 0,
      minutesWatched: animeStats['minutesWatched'] as int? ?? 0,
      meanScore: (animeStats['meanScore'] as num?)?.toDouble(),
      mangaCount: mangaStats['count'] as int? ?? 0,
      chaptersRead: mangaStats['chaptersRead'] as int? ?? 0,
      animeScoreDeviation: (animeStats['standardDeviation'] as num?)
          ?.toDouble(),
      mangaScoreDeviation: (mangaStats['standardDeviation'] as num?)
          ?.toDouble(),
      favorites: {
        for (final category in ProfileFavoriteCategory.values)
          category: ProfileFavoritesPage.fromJson(
            favorites?[category.name] as Map<String, dynamic>?,
            category,
          ),
      },
    );
  }

  String get daysWatched => (minutesWatched / 1440).toStringAsFixed(1);
}
