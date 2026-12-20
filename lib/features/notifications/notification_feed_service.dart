import 'package:thadam/core/network/anilist_client.dart';
import 'package:thadam/features/home/models/home_models.dart';

enum NoticeFilter {
  all('All', []),
  likes('Likes', [
    'ACTIVITY_LIKE',
    'ACTIVITY_REPLY_LIKE',
    'THREAD_LIKE',
    'THREAD_COMMENT_LIKE',
  ]),
  followed('Followed', ['FOLLOWING']),
  airing('Airing', ['AIRING']),
  forum('Forum', [
    'THREAD_COMMENT_MENTION',
    'THREAD_SUBSCRIBED',
    'THREAD_COMMENT_REPLY',
    'THREAD_LIKE',
    'THREAD_COMMENT_LIKE',
  ]),
  media('Media', [
    'RELATED_MEDIA_ADDITION',
    'MEDIA_DATA_CHANGE',
    'MEDIA_MERGE',
    'MEDIA_DELETION',
  ]),
  submission('Submission', [
    'MEDIA_SUBMISSION_UPDATE',
    'STAFF_SUBMISSION_UPDATE',
    'CHARACTER_SUBMISSION_UPDATE',
  ]);

  const NoticeFilter(this.label, this.types);
  final String label;
  final List<String> types;

  static NoticeFilter forType(String type) {
    for (final filter in values) {
      if (filter.types.contains(type)) return filter;
    }
    return NoticeFilter.all;
  }
}

class AniListNotice {
  AniListNotice.fromJson(Map<String, dynamic> json)
    : id = json['id'] as int,
      type = json['type'] as String? ?? '',
      createdAt = DateTime.fromMillisecondsSinceEpoch(
        (json['createdAt'] as int) * 1000,
      ),
      actor = _text(json['user']?['name']),
      actorId = json['user']?['id'] as int?,
      avatar = _text(json['user']?['avatar']?['medium']),
      contextText = _text(json['context']),
      activityId = json['activityId'] as int?,
      episode = json['episode'] as int?,
      media = switch (json['media']) {
        final Map<String, dynamic> item when item['id'] is int =>
          MediaItem.fromJson(item),
        _ => null,
      },
      entityId = (json['staff']?['id'] ?? json['character']?['id']) as int?,
      entityKind = json['staff'] != null
          ? 'Staff'
          : json['character'] != null
          ? 'Character'
          : null,
      topic =
          _text(json['thread']?['title']) ??
          _text(json['submittedTitle']) ??
          _text(json['staff']?['name']?['full']) ??
          _text(json['character']?['name']?['full']) ??
          _text(json['deletedMediaTitle']),
      mergedTitles = (json['deletedMediaTitles'] as List? ?? [])
          .whereType<String>()
          .join(', '),
      submissionStatus = _text(json['status']),
      note = _text(json['notes']) ?? _text(json['reason']),
      webUrl = _webUri(
        _text(json['comment']?['siteUrl']) ??
            _text(json['thread']?['siteUrl']) ??
            _text(json['user']?['siteUrl']),
      );

  final int id;
  final String type;
  final DateTime createdAt;
  final String? actor;
  final int? actorId;
  final String? avatar;
  final String? contextText;
  final int? activityId;
  final int? episode;
  final MediaItem? media;
  final int? entityId;
  final String? entityKind;
  final String? topic;
  final String mergedTitles;
  final String? submissionStatus;
  final String? note;
  final Uri? webUrl;

  NoticeFilter get category => NoticeFilter.forType(type);

  String get title {
    final name = actor ?? 'An AniList user';
    return switch (type) {
      'ACTIVITY_LIKE' => '$name liked your activity',
      'ACTIVITY_REPLY_LIKE' => '$name liked your activity reply',
      'ACTIVITY_MESSAGE' => '$name sent you a message',
      'ACTIVITY_MENTION' => '$name mentioned you in an activity',
      'ACTIVITY_REPLY' => '$name replied to your activity',
      'ACTIVITY_REPLY_SUBSCRIBED' => '$name replied to an activity you follow',
      'FOLLOWING' => '$name followed you',
      'AIRING' =>
        episode == null ? 'An episode aired' : 'Episode $episode aired',
      'THREAD_COMMENT_MENTION' => '$name mentioned you in the forum',
      'THREAD_COMMENT_REPLY' => '$name replied to your forum comment',
      'THREAD_SUBSCRIBED' => '$name commented on a thread you follow',
      'THREAD_LIKE' => '$name liked your thread',
      'THREAD_COMMENT_LIKE' => '$name liked your forum comment',
      'RELATED_MEDIA_ADDITION' => 'Related media added',
      'MEDIA_DATA_CHANGE' => 'Media details updated',
      'MEDIA_MERGE' => 'Media entries merged',
      'MEDIA_DELETION' => 'Media entry removed',
      'MEDIA_SUBMISSION_UPDATE' => 'Media submission updated',
      'STAFF_SUBMISSION_UPDATE' => 'Staff submission updated',
      'CHARACTER_SUBMISSION_UPDATE' => 'Character submission updated',
      _ => contextText ?? 'AniList notification',
    };
  }

  List<String> get details => [
    if (media?.title ?? topic case final name?) name,
    if (submissionStatus case final status?)
      status.toLowerCase().replaceAll('_', ' '),
    if (mergedTitles.isNotEmpty) mergedTitles,
  ];
}

class NoticePage {
  NoticePage.fromJson(Map<String, dynamic> json)
    : items = (json['notifications'] as List)
          .whereType<Map<String, dynamic>>()
          .map(AniListNotice.fromJson)
          .toList(growable: false),
      hasMore = json['pageInfo']?['hasNextPage'] == true;

  final List<AniListNotice> items;
  final bool hasMore;
}

class NotificationFeedService {
  NotificationFeedService(this._client);

  final AnilistClient _client;

  static const _base = 'id type createdAt';
  static const _person = 'user { id name avatar { medium } siteUrl }';
  static const _activity = '$_base activityId context $_person';
  static const _thread = '$_base context $_person thread { title siteUrl }';
  static const _comment = '$_thread comment { siteUrl }';
  static const _media =
      'media { id title { english romaji native } coverImage { large } '
      'bannerImage type status format episodes chapters isAdult }';
  static const _submission = '$_base status notes';

  Future<NoticePage> fetchPage(NoticeFilter filter, int page) async {
    if (_client.viewerId == null) {
      throw StateError('Connect AniList to view notifications.');
    }
    const query =
        r'''
      query ThadamNotifications($page: Int!, $types: [NotificationType]) {
        Page(page: $page, perPage: 20) {
          pageInfo { hasNextPage }
          notifications(type_in: $types, resetNotificationCount: false) {
    '''
        '''
            ... on AiringNotification { $_base episode $_media }
            ... on FollowingNotification { $_base context $_person }
            ... on ActivityMessageNotification { $_activity }
            ... on ActivityMentionNotification { $_activity }
            ... on ActivityReplyNotification { $_activity }
            ... on ActivityReplySubscribedNotification { $_activity }
            ... on ActivityLikeNotification { $_activity }
            ... on ActivityReplyLikeNotification { $_activity }
            ... on ThreadCommentMentionNotification { $_comment }
            ... on ThreadCommentReplyNotification { $_comment }
            ... on ThreadCommentSubscribedNotification { $_comment }
            ... on ThreadCommentLikeNotification { $_comment }
            ... on ThreadLikeNotification { $_thread }
            ... on RelatedMediaAdditionNotification { $_base context $_media }
            ... on MediaDataChangeNotification { $_base context reason $_media }
            ... on MediaMergeNotification { $_base context reason deletedMediaTitles $_media }
            ... on MediaDeletionNotification { $_base context reason deletedMediaTitle }
            ... on MediaSubmissionUpdateNotification { $_submission submittedTitle $_media }
            ... on StaffSubmissionUpdateNotification { $_submission staff { id name { full } } }
            ... on CharacterSubmissionUpdateNotification { $_submission character { id name { full } } }
          }
        }
      }
    ''';
    final response = await _client.query(
      query,
      variables: {
        'page': page,
        if (filter.types.isNotEmpty) 'types': filter.types,
      },
    );
    return NoticePage.fromJson(response['Page'] as Map<String, dynamic>);
  }
}

String? _text(Object? value) =>
    value is String && value.trim().isNotEmpty ? value.trim() : null;

Uri? _webUri(String? value) {
  final uri = value == null ? null : Uri.tryParse(value);
  return uri != null &&
          uri.host == 'anilist.co' &&
          (uri.scheme == 'https' || uri.scheme == 'http')
      ? uri
      : null;
}
