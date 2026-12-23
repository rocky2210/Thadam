import 'package:thadam/core/network/anilist_client.dart';

Future<Map<String, dynamic>> saveAniListProgress(
  AnilistClient client, {
  required int entryId,
  required int progress,
  String? status,
}) async {
  // A progress-only update must leave the existing list status untouched.
  const progressOnly = r'''
    mutation UpdateProgress($id: Int!, $progress: Int!) {
      SaveMediaListEntry(id: $id, progress: $progress) {
        id progress status updatedAt completedAt { year month day }
      }
    }
  ''';
  const withStatus = r'''
    mutation UpdateProgressAndStatus($id: Int!, $progress: Int!, $status: MediaListStatus!) {
      SaveMediaListEntry(id: $id, progress: $progress, status: $status) {
        id progress status updatedAt completedAt { year month day }
      }
    }
  ''';
  final data = await client.query(
    status == null ? progressOnly : withStatus,
    variables: {
      'id': entryId,
      'progress': progress,
      if (status != null) 'status': status,
    },
  );
  final saved = data['SaveMediaListEntry'];
  if (saved is! Map<String, dynamic> ||
      saved['id'] != entryId ||
      saved['progress'] is! int) {
    throw const AnilistException(
      'AniList did not confirm the progress update.',
    );
  }
  return saved;
}
