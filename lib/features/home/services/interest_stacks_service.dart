import 'dart:convert';

import 'package:thadam/core/constants/app_constants.dart';
import 'package:thadam/core/network/anilist_client.dart';
import 'package:thadam/features/home/models/home_models.dart';
import 'package:http/http.dart' as http;

class InterestStack {
  InterestStack.fromJson(Map<String, dynamic> json)
    : id = json['mal_id'] as int,
      anime = json['stack_type'] == 'anime',
      title = json['title'] as String,
      description = json['description'] as String? ?? '',
      author = json['author_username'] as String? ?? '',
      count = json['entry_count'] as int? ?? 0,
      restacks = json['restack_count'] as int? ?? 0,
      entries = (json['entries'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(InterestStackEntry.fromJson)
          .toList(growable: false);

  final int id;
  final bool anime;
  final String title;
  final String description;
  final String author;
  final int count;
  final int restacks;
  final List<InterestStackEntry> entries;

  Uri get source => Uri.https('myanimelist.net', '/stacks/$id');
  String get countLabel => '$count ${count == 1 ? 'title' : 'titles'}';
}

class InterestStackEntry {
  InterestStackEntry.fromJson(Map<String, dynamic> json)
    : malId = json['mal_id'] as int,
      title = json['title'] as String,
      englishTitle = json['title_english'] as String?,
      cover = (json['images'] as Map?)?['jpg']?['image_url'] as String?,
      format = json['type'] as String?,
      authorScore = json['author_score'] as num?;

  final int malId;
  final String title;
  final String? englishTitle;
  final String? cover;
  final String? format;
  final num? authorScore;
}

class InterestStacksService {
  InterestStacksService(this._anilist);

  InterestStacksService.publicCatalog() : _anilist = null;

  final AnilistClient? _anilist;
  Future<void> _nextRequest = Future<void>.value();
  final _details = <(int, bool), Future<InterestStack>>{};

  static const _lookup = r'''
    query StackMedia($malId: Int!, $type: MediaType!, $isAdult: Boolean) {
      Page(page: 1, perPage: 1) {
        media(idMal: $malId, type: $type, isAdult: $isAdult) {
          id type format status episodes chapters averageScore isAdult
          title { romaji english native }
          coverImage { large }
        }
      }
    }
  ''';

  Future<({List<InterestStack> items, bool hasNext})> browse({
    required bool anime,
    required bool showAdultContent,
    String search = '',
    int page = 1,
    int limit = 20,
  }) async {
    final json = await _get('/v1/stacks', {
      'stack_type': anime ? 'anime' : 'manga',
      if (search.isNotEmpty) 'q': search,
      if (!showAdultContent) 'sfw': 'true',
      'order_by': 'restack_count',
      'sort': 'desc',
      'page': '$page',
      'limit': '$limit',
    });
    return (
      items: (json['data'] as List)
          .cast<Map<String, dynamic>>()
          .map(InterestStack.fromJson)
          .toList(growable: false),
      hasNext: (json['pagination'] as Map?)?['has_next_page'] == true,
    );
  }

  Future<InterestStack> detail(int id, {required bool showAdultContent}) {
    final key = (id, showAdultContent);
    final cached = _details[key];
    if (cached != null) return cached;
    if (_details.length >= 24) _details.remove(_details.keys.first);
    final request =
        _get('/v1/stacks/$id', {if (!showAdultContent) 'sfw': 'true'}).then(
          (json) =>
              InterestStack.fromJson(json['data'] as Map<String, dynamic>),
        );
    _details[key] = request;
    return request.onError<Object>((error, stack) {
      if (identical(_details[key], request)) _details.remove(key);
      Error.throwWithStackTrace(error, stack);
    });
  }

  Future<MediaItem?> resolveMedia(
    InterestStackEntry entry, {
    required bool anime,
    required bool showAdultContent,
  }) async {
    final data = await _anilist!.query(
      _lookup,
      variables: {
        'malId': entry.malId,
        'type': anime ? 'ANIME' : 'MANGA',
        'isAdult': showAdultContent ? null : false,
      },
    );
    final results = (data['Page'] as Map)['media'] as List;
    return results.isEmpty
        ? null
        : MediaItem.fromJson(results.first as Map<String, dynamic>);
  }

  Future<Map<String, dynamic>> _get(
    String path,
    Map<String, String> parameters,
  ) async {
    final slot = _nextRequest;
    _nextRequest = slot.then(
      (_) => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await slot;
    final response = await http
        .get(Uri.https('api.tenrai.org', path, parameters))
        .timeout(const Duration(seconds: AppConstants.networkTimeoutSeconds));
    if (response.statusCode != 200) {
      throw const FormatException('Tenrai could not load interest stacks.');
    }
    return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
  }
}
