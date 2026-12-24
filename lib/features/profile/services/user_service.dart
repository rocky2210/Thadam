import 'package:thadam/core/network/anilist_client.dart';
import 'package:thadam/features/home/models/home_models.dart';
import 'package:thadam/features/list/models/media_list_models.dart';
import 'package:thadam/features/profile/models/profile_favorites.dart';
import 'package:thadam/features/profile/models/user_profile.dart';

enum UserConnections {
  followers('Followers'),
  following('Following');

  const UserConnections(this.label);
  final String label;
}

typedef UserSummary = ({int id, String name, String? avatar});
typedef UserRelationship = ({bool isFollowing, bool followsYou});
typedef PublicListItem = ({
  MediaListEntry entry,
  MediaItem media,
  String? thumbnail,
});

class UserService {
  final AnilistClient _client;

  UserService({required AnilistClient client}) : _client = client;

  Future<List<Map<String, dynamic>>> statisticsEntries(
    int viewerId, {
    required bool anime,
  }) async {
    if (_client.viewerId != viewerId) throw StateError('Account changed');
    final result = await _client.query(
      r'''
        query ProfileStatistics($id: Int!, $type: MediaType!) {
          MediaListCollection(userId: $id, type: $type) {
            lists {
              entries {
                id status progress progressVolumes
                score(format: POINT_10_DECIMAL)
                media { format isAdult }
              }
            }
          }
        }
      ''',
      variables: {'id': viewerId, 'type': anime ? 'ANIME' : 'MANGA'},
    );
    if (_client.viewerId != viewerId) throw StateError('Account changed');
    // Entries can appear in both a status list and multiple custom lists.
    final unique = <int, Map<String, dynamic>>{};
    for (final list in result['MediaListCollection']['lists'] as List) {
      for (final entry in list['entries'] as List) {
        unique[entry['id']] = entry;
      }
    }
    return unique.values.toList();
  }

  static const _favoritesPageSize = 25;

  static String _favoriteConnection(
    ProfileFavoriteCategory category,
    String page,
  ) {
    final fields = switch (category) {
      ProfileFavoriteCategory.anime || ProfileFavoriteCategory.manga =>
        'type status episodes chapters title { romaji english native } '
            'coverImage { large } isAdult',
      ProfileFavoriteCategory.studios => 'name',
      _ => 'name { full } image { large }',
    };
    return '${category.name}(page: $page, perPage: $_favoritesPageSize) '
        '{ pageInfo { hasNextPage } nodes { id $fields } }';
  }

  static final String _profileFields =
      '''
      id
      name
      about(asHtml: false)
      avatar {
        large
        medium
      }
      bannerImage
      statistics {
        anime {
          count
          statuses { status count }
          meanScore
          standardDeviation
          minutesWatched
          episodesWatched
        }
        manga {
          count
          statuses { status count }
          meanScore
          standardDeviation
          chaptersRead
          volumesRead
        }
      }
      favourites {
        ${ProfileFavoriteCategory.values.map((category) => _favoriteConnection(category, '1')).join('\n')}
      }
  ''';
  static final String _query =
      'query CurrentUser { Viewer { $_profileFields }}';

  Future<ProfileFavoritesPage> fetchFavorites(
    int userId,
    ProfileFavoriteCategory category,
    int page,
  ) async {
    final connection = _favoriteConnection(category, r'$page');
    final result = await _client.query(
      r'query ThadamFavorites($id: Int!, $page: Int!) { User(id: $id) '
      '{ favourites { $connection } } }',
      variables: {'id': userId, 'page': page},
    );
    final favorites = result['User']?['favourites'] as Map<String, dynamic>?;
    return ProfileFavoritesPage.fromJson(
      favorites?[category.name] as Map<String, dynamic>?,
      category,
    );
  }

  Future<({UserProfile profile, UserRelationship relationship})> fetchProfile(
    int userId,
  ) async {
    final data = await _client.query(
      r'query ThadamUserProfile($id: Int!) { User(id: $id) '
      '{ $_profileFields isFollowing isFollower }}',
      variables: {'id': userId},
    );
    final user = data['User'] as Map<String, dynamic>?;
    if (user == null) throw StateError('This profile is unavailable.');
    return (
      profile: UserProfile.fromJson(user),
      relationship: _relationship(user),
    );
  }

  Future<UserRelationship> toggleFollow(int userId) async {
    final data = await _client.query(
      r'''mutation ThadamFollowUser($id: Int!) {
        ToggleFollow(userId: $id) { isFollowing isFollower }
      }''',
      variables: {'id': userId},
    );
    return _relationship(data['ToggleFollow'] as Map<String, dynamic>);
  }

  UserRelationship _relationship(Map<String, dynamic> user) => (
    isFollowing: user['isFollowing'] == true,
    followsYou: user['isFollower'] == true,
  );

  Future<({List<UserSummary> items, bool hasMore})> fetchConnections(
    int userId,
    UserConnections connections,
    int page,
  ) async {
    final field = connections.name;
    final data = await _client.query(
      r'query ThadamConnections($id: Int!, $page: Int!) {'
      r'Page(page: $page, perPage: 25) { pageInfo { hasNextPage } '
      '$field(userId: \$id) { id name avatar { medium } } }}',
      variables: {'id': userId, 'page': page},
    );
    final result = data['Page'] as Map<String, dynamic>;
    return (
      items: [
        for (final user
            in (result[field] as List).whereType<Map<String, dynamic>>())
          (
            id: user['id'] as int,
            name: user['name'] as String,
            avatar: user['avatar']?['medium'] as String?,
          ),
      ],
      hasMore: result['pageInfo']?['hasNextPage'] == true,
    );
  }

  Future<({List<PublicListItem> items, bool hasMore})> fetchPublicList({
    required int userId,
    required bool anime,
    required int page,
    String? status,
  }) async {
    final data = await _client.query(
      r'''query ThadamUserList($id: Int!, $type: MediaType!, $page: Int!, $status: MediaListStatus) {
        Page(page: $page, perPage: 25) {
          pageInfo { hasNextPage }
          mediaList(userId: $id, type: $type, status: $status, sort: UPDATED_TIME_DESC) {
            id private status progress
            media {
              id type status title { english romaji native }
              coverImage { large medium } bannerImage episodes chapters averageScore isAdult
            }
          }
        }
      }''',
      variables: {
        'id': userId,
        'type': anime ? 'ANIME' : 'MANGA',
        'page': page,
        if (status != null) 'status': status,
      },
    );
    final result = data['Page'] as Map<String, dynamic>;
    return (
      items: (result['mediaList'] as List)
          .whereType<Map<String, dynamic>>()
          .where(
            (entry) => entry['private'] != true && entry['media']?['id'] is int,
          )
          .map((json) {
            final entry = MediaListEntry.fromJson(json);
            final media = json['media'] as Map<String, dynamic>;
            return (
              entry: entry,
              thumbnail: media['coverImage']?['medium'] as String?,
              media: MediaItem(
                id: entry.mediaId,
                title: entry.title,
                coverImage: entry.coverImage,
                bannerImage: entry.bannerImage,
                type: entry.type,
                status: entry.mediaStatus,
                episodes: entry.episodes,
                chapters: entry.chapters,
                averageScore: (media['averageScore'] as num?)?.toDouble(),
                isAdult: media['isAdult'] as bool?,
              ),
            );
          })
          .toList(growable: false),
      hasMore: result['pageInfo']?['hasNextPage'] == true,
    );
  }

  // AniList's PageInfo.total is approximate; count IDs using hasNextPage.
  Future<String?> _socialCount(int userId, String field) async {
    final ids = <int>{};
    try {
      for (var page = 1; page <= 100; page++) {
        final response = await _client.query(
          'query Social(\$id: Int!, \$page: Int) { Page(page: \$page, perPage: 50) { pageInfo { hasNextPage } $field(userId: \$id) { id } } }',
          variables: {'id': userId, 'page': page},
        );
        final result = response['Page'] as Map<String, dynamic>;
        for (final user in result[field] as List? ?? []) {
          final id = user['id'];
          if (id is int) ids.add(id);
        }
        if (result['pageInfo']?['hasNextPage'] != true) return '${ids.length}';
      }
      return '${ids.length}+';
    } catch (_) {
      return null;
    }
  }

  Future<List<String?>> fetchSocialCounts(int userId) => Future.wait([
    _socialCount(userId, 'followers'),
    _socialCount(userId, 'following'),
  ]);

  Future<UserProfile?> fetchCurrentUser() async {
    try {
      final res = await _client.query(_query);
      final viewer = res['Viewer'] as Map<String, dynamic>?;
      if (viewer == null) return null;
      return UserProfile.fromJson(viewer);
    } catch (_) {
      return null;
    }
  }
}
