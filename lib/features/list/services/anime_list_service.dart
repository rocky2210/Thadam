import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:thadam/core/network/anilist_client.dart';
import 'package:thadam/features/list/models/custom_list_options.dart';
import 'package:thadam/features/list/services/media_list_store.dart';

class AnimeListService {
  final AnilistClient _client;
  final MediaListStore _store;
  final progressChanges =
      ValueNotifier<
        ({int? viewerId, int entryId, Map<String, dynamic> saved})?
      >(null);

  AnimeListService({
    required AnilistClient client,
    required MediaListStore store,
  }) : _client = client,
       _store = store;

  static const String _query = r'''
  query AnimeList($userId: Int) {
    MediaListCollection(userId: $userId, type: ANIME) {
      user { mediaListOptions { animeList { customLists } } }
      lists {
        name
        status
        isCustomList
        entries {
          private
          id
          status
          score
          progress
          repeat
          updatedAt
          completedAt { year month day }
          media {
            isAdult
            id
            title { romaji english native }
            coverImage { large medium }
            bannerImage
            type
            episodes
            startDate { year }
            status
            nextAiringEpisode { episode timeUntilAiring airingAt }
          }
        }
      }
    }
  }
  ''';

  Future<Map<String, dynamic>> fetchAnimeList(int userId) async {
    final data = await _client.query(_query, variables: {'userId': userId});
    return includeEmptyCustomLists(data, 'animeList');
  }

  Future<Map<String, dynamic>> updateProgress({
    required int entryId,
    required int progress,
    String? status,
  }) async {
    const mutation = r'''
    mutation SaveMediaListEntry($id: Int, $progress: Int, $status: MediaListStatus) {
      SaveMediaListEntry(id: $id, progress: $progress, status: $status) {
        id
        progress
        status
        updatedAt
        completedAt { year }
      }
    }
    ''';
    final viewerId = _client.viewerId;
    final data = await _client.query(
      mutation,
      variables: {'id': entryId, 'progress': progress, 'status': status},
    );
    final saved = data['SaveMediaListEntry'] as Map<String, dynamic>;
    if (viewerId != null) {
      unawaited(_store.applySavedEntry(viewerId, 'ANIME', entryId, saved));
    }
    if (viewerId == _client.viewerId) {
      progressChanges.value = (
        viewerId: viewerId,
        entryId: entryId,
        saved: saved,
      );
    }
    return saved;
  }

  Future<Map<String, dynamic>> updateStatus({
    required int entryId,
    required String status,
  }) async {
    const mutation = r'''
    mutation SaveMediaListStatus($id: Int, $status: MediaListStatus) {
      SaveMediaListEntry(id: $id, status: $status) { id status progress updatedAt completedAt { year } }
    }
    ''';
    final viewerId = _client.viewerId;
    final data = await _client.query(
      mutation,
      variables: {'id': entryId, 'status': status},
    );
    final saved = data['SaveMediaListEntry'] as Map<String, dynamic>;
    if (viewerId != null) {
      unawaited(_store.applySavedEntry(viewerId, 'ANIME', entryId, saved));
    }
    return saved;
  }
}
