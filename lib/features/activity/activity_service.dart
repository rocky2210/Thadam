import 'package:thadam/core/network/anilist_client.dart';
import 'package:thadam/features/home/models/home_models.dart';

enum ActivityScope {
  self('Self'),
  following('Following'),
  global('Global');

  const ActivityScope(this.label);
  final String label;
}

enum ActivityFilter {
  all,
  status,
  messages,
  list;

  String label(ActivityScope scope) => switch (this) {
    all => 'All',
    status => scope == ActivityScope.self ? 'Status' : 'Text status',
    messages => 'Messages',
    list => scope == ActivityScope.self ? 'List' : 'List progress',
  };

  List<String>? types(ActivityScope scope) => switch (this) {
    all =>
      scope == ActivityScope.self
          ? null
          : const ['TEXT', 'ANIME_LIST', 'MANGA_LIST'],
    status => const ['TEXT'],
    messages => const ['MESSAGE'],
    list => const ['ANIME_LIST', 'MANGA_LIST'],
  };
}

typedef ActivityLike = ({bool liked, int count});

class ActivityPost {
  ActivityPost.fromJson(Map<String, dynamic> json)
    : id = json['id'] as int,
      createdAt = _date(json),
      author = ActivityAuthor.fromJson(json['author']),
      recipient = switch (json['recipient']) {
        final Map<String, dynamic> value => ActivityAuthor.fromJson(value),
        _ => null,
      },
      text = json['body'] as String?,
      status = json['status'] as String?,
      progress = json['progress'] as String?,
      media = switch (json['media']) {
        final Map<String, dynamic> value when value['id'] is int =>
          MediaItem.fromJson(value),
        _ => null,
      },
      like = _like(json),
      replyCount = json['replyCount'] as int? ?? 0,
      locked = json['isLocked'] == true,
      isPrivate = json['isPrivate'] == true;

  final int id;
  final DateTime createdAt;
  final ActivityAuthor author;
  final ActivityAuthor? recipient;
  final String? text;
  final String? status;
  final String? progress;
  final MediaItem? media;
  final ActivityLike like;
  final int replyCount;
  final bool locked;
  final bool isPrivate;
}

class ActivityReply {
  ActivityReply.fromJson(Map<String, dynamic> json)
    : id = json['id'] as int,
      createdAt = _date(json),
      author = ActivityAuthor.fromJson(json['user']),
      text = json['text'] as String? ?? '',
      like = _like(json);

  final int id;
  final DateTime createdAt;
  final ActivityAuthor author;
  final String text;
  final ActivityLike like;
}

class ActivityAuthor {
  ActivityAuthor.fromJson(Map<String, dynamic>? json)
    : id = json?['id'] as int?,
      name = json?['name'] as String? ?? 'AniList user',
      avatar = json?['avatar']?['medium'] as String?;

  final int? id;
  final String name;
  final String? avatar;
}

class ActivityPage<T> {
  ActivityPage.fromJson(
    Map<String, dynamic> json,
    String key,
    T Function(Map<String, dynamic>) decode,
  ) : items = (json[key] as List)
          .whereType<Map<String, dynamic>>()
          .map(decode)
          .toList(growable: false),
      hasMore = json['pageInfo']?['hasNextPage'] == true;

  final List<T> items;
  final bool hasMore;
}

class ActivityService {
  ActivityService(this._client);

  final AnilistClient _client;
  int? get viewerId => _client.viewerId;

  static const _author = 'id name avatar { medium }';
  static const _likeFields = 'isLiked likeCount';
  static const _common = 'id createdAt replyCount isLocked $_likeFields';
  static const _replyFields =
      'id createdAt text(asHtml: false) '
      '$_likeFields user { $_author }';
  static const _postFields =
      '''
    ... on TextActivity {
      $_common body: text(asHtml: false) author: user { $_author }
    }
    ... on MessageActivity {
      $_common isPrivate body: message(asHtml: false)
      author: messenger { $_author } recipient { $_author }
    }
    ... on ListActivity {
      $_common status progress author: user { $_author }
      media { id title { romaji english native } type status
        format episodes chapters isAdult coverImage { large } bannerImage }
    }
  ''';

  Future<ActivityPage<ActivityPost>> fetchFeed(
    ActivityScope scope,
    ActivityFilter filter,
    int page, {
    int? userId,
  }) async {
    const query =
        r'''
      query ThadamActivity($page: Int!, $user: Int, $following: Boolean, $types: [ActivityType]) {
        Page(page: $page, perPage: 20) {
          pageInfo { hasNextPage }
          activities(userId: $user, isFollowing: $following, type_in: $types, sort: ID_DESC) {
    '''
        '''
            $_postFields
          }
        }
      }
    ''';
    final viewer =
        userId ?? (scope == ActivityScope.global ? null : _requireViewer());
    final result = await _client.query(
      query,
      variables: {
        'page': page,
        if (scope == ActivityScope.self) 'user': viewer,
        if (scope == ActivityScope.following) 'following': true,
        if (filter.types(scope) case final types?) 'types': types,
      },
    );
    return ActivityPage.fromJson(
      result['Page'] as Map<String, dynamic>,
      'activities',
      ActivityPost.fromJson,
    );
  }

  Future<ActivityPost> fetchPost(int id) async {
    final result = await _client.query(
      r'query ThadamActivityPost($id: Int!) { Activity(id: $id) '
      '{ $_postFields }}',
      variables: {'id': id},
    );
    final post = result['Activity'] as Map<String, dynamic>?;
    if (post == null) throw StateError('Activity unavailable.');
    return ActivityPost.fromJson(post);
  }

  Future<ActivityPage<ActivityReply>> fetchReplies(
    int activityId,
    int page,
  ) async {
    const query =
        r'''
      query ThadamActivityReplies($id: Int!, $page: Int!) {
        Page(page: $page, perPage: 25) {
          pageInfo { hasNextPage }
    '''
        '''
          activityReplies(activityId: \$id) { $_replyFields }
        }
      }
    ''';
    final result = await _client.query(
      query,
      variables: {'id': activityId, 'page': page},
    );
    return ActivityPage.fromJson(
      result['Page'] as Map<String, dynamic>,
      'activityReplies',
      ActivityReply.fromJson,
    );
  }

  Future<ActivityPage<ActivityAuthor>> fetchLikedMembers(
    int id,
    int page, {
    required bool reply,
  }) async {
    const query =
        r'''
        query ThadamActivityLikes($id: Int!, $type: LikeableType!, $page: Int!) {
          Page(page: $page, perPage: 50) {
            pageInfo { hasNextPage }
            likes(likeableId: $id, type: $type) {
        '''
        '''
              $_author
            }
          }
        }
        ''';
    final result = await _client.query(
      query,
      variables: {
        'id': id,
        'type': reply ? 'ACTIVITY_REPLY' : 'ACTIVITY',
        'page': page,
      },
    );
    return ActivityPage.fromJson(
      result['Page'] as Map<String, dynamic>,
      'likes',
      ActivityAuthor.fromJson,
    );
  }

  Future<ActivityLike> toggleLike(int id, {required bool reply}) async {
    _requireViewer();
    const query =
        r'''
      mutation ThadamActivityLike($id: Int!, $type: LikeableType!) {
        ToggleLikeV2(id: $id, type: $type) {
    '''
        '''
          ... on TextActivity { $_likeFields }
          ... on ListActivity { $_likeFields }
          ... on MessageActivity { $_likeFields }
          ... on ActivityReply { $_likeFields }
        }
      }
    ''';
    final result = await _client.query(
      query,
      variables: {'id': id, 'type': reply ? 'ACTIVITY_REPLY' : 'ACTIVITY'},
    );
    return _like(result['ToggleLikeV2'] as Map<String, dynamic>);
  }

  Future<ActivityReply> sendReply(int activityId, String text) async {
    _requireViewer();
    final result = await _client.query(
      r'mutation ThadamActivityReply($id: Int!, $text: String!) {'
      r'SaveActivityReply(activityId: $id, text: $text) '
      '{ $_replyFields }}',
      variables: {'id': activityId, 'text': text},
    );
    return ActivityReply.fromJson(
      result['SaveActivityReply'] as Map<String, dynamic>,
    );
  }

  int _requireViewer() =>
      viewerId ?? (throw StateError('Connect AniList first.'));
}

DateTime _date(Map<String, dynamic> json) =>
    DateTime.fromMillisecondsSinceEpoch((json['createdAt'] as int) * 1000);

ActivityLike _like(Map<String, dynamic> json) =>
    (liked: json['isLiked'] == true, count: json['likeCount'] as int? ?? 0);
