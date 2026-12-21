import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:app_links/app_links.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:thadam/features/auth/services/account_identity_cache.dart';
import 'package:url_launcher/url_launcher.dart';

typedef Json = Map<String, dynamic>;
List<Json> rows(dynamic value) =>
    value is List ? value.whereType<Json>().toList() : [];
Json object(dynamic value) => value is Json ? value : {};

class MyAnimeListError implements Exception {
  final String message;
  final int? status;
  const MyAnimeListError(this.message, [this.status]);
  @override
  String toString() => message;
}

String problem(Object? error) => error is MyAnimeListError
    ? error.message
    : 'Could not reach MyAnimeList. Please try again.';

final malClient = MyAnimeListClient._();

class MyAnimeListClient extends ChangeNotifier {
  MyAnimeListClient._();
  String _clientId = const String.fromEnvironment('MAL_CLIENT_ID');
  static const _redirect = 'thadam://auth';
  static const _sessionKey = 'myanimelist.session';
  static const _pendingKey = 'myanimelist.pkce';
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(migrateWithBackup: true, resetOnError: false),
  );
  final _http = http.Client();
  final _identity = AccountIdentityCache(_storage, 'myanimelist.identity');
  Json? get identity => _identity.value;
  final changes = ValueNotifier(0);
  Json? profile;
  Json? _session;
  Future<void>? _refreshing;
  bool _exchanging = false;
  bool _disconnecting = false;
  bool waiting = false;
  String? error;
  bool get connected => _session != null;
  int generation = 0;
  int get _now => DateTime.now().millisecondsSinceEpoch ~/ 1000;

  Future<void> init() async {
    if (_clientId.isEmpty) {
      try {
        _clientId =
            await const MethodChannel(
              'dev.thadam.client/mal',
            ).invokeMethod<String>('clientId') ??
            '';
      } on PlatformException {
        error = 'Could not read the Android MyAnimeList configuration.';
      } on MissingPluginException {
        // Non-Android builds can supply MAL_CLIENT_ID using --dart-define.
      }
    }
    try {
      final raw = await _storage.read(key: _sessionKey);
      if (raw != null) {
        _session = jsonDecode(raw) as Json;
        await _identity.restore();
      }
    } catch (_) {
      error = 'Could not restore MyAnimeList sign-in.';
    }
    // app_links delivers the startup URI as well as links received while running.
    AppLinks().uriLinkStream.listen(
      _callback,
      onError: (Object e) {
        if (waiting) _fail('Could not receive the MyAnimeList callback.');
      },
    );
    try {
      final initial = await AppLinks().getInitialLink();
      if (initial != null) unawaited(_callback(initial));
    } on Exception {
      // The stream above can still receive subsequent sign-in links.
    }
  }

  String _random() {
    final random = Random.secure();
    return base64Url
        .encode(List.generate(32, (_) => random.nextInt(256)))
        .replaceAll('=', '');
  }

  void _fail(String message) {
    waiting = false;
    error = message;
    notifyListeners();
  }

  Future<void> signIn() async {
    if (_exchanging || connected) return;
    if (_clientId.isEmpty) {
      _fail('MyAnimeList client ID is missing from this build.');
      return;
    }
    error = null;
    waiting = true;
    notifyListeners();
    final verifier = _random();
    final state = 'mal-${_random()}';
    try {
      await _storage.write(
        key: _pendingKey,
        value: jsonEncode({
          'state': state,
          'verifier': verifier,
          'expires': _now + 600,
        }),
      );
      final url = Uri.https('myanimelist.net', '/v1/oauth2/authorize', {
        'response_type': 'code',
        'client_id': _clientId,
        'redirect_uri': _redirect,
        'state': state,
        'code_challenge_method': 'plain',
        'code_challenge': verifier,
      });
      if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
        _fail('Could not open the sign-in page.');
      }
    } catch (_) {
      _fail('Could not start MyAnimeList sign-in.');
    }
  }

  Future<void> _callback(Uri uri) async {
    if (uri.scheme != 'thadam' ||
        uri.authority != 'auth' ||
        (uri.path.isNotEmpty && uri.path != '/') ||
        !(uri.queryParameters['state'] ?? '').startsWith('mal-') ||
        _exchanging ||
        connected) {
      return;
    }
    _exchanging = true;
    try {
      final raw = await _storage.read(key: _pendingKey);
      if (raw == null) return;
      final pending = jsonDecode(raw) as Json;
      final params = uri.queryParameters;
      if (params['state'] != pending['state']) return;
      await _storage.delete(key: _pendingKey);
      if (_now > pending['expires'] ||
          params['code'] == null ||
          params.containsKey('error')) {
        _fail('Sign-in cancelled or expired. Please try again.');
        return;
      }
      await _token({
        'grant_type': 'authorization_code',
        'redirect_uri': _redirect,
        'code': params['code']!,
        'code_verifier': pending['verifier'],
      });
      generation++;
      error = null;
      waiting = false;
      notifyListeners();
    } catch (e) {
      _fail(problem(e));
    } finally {
      _exchanging = false;
    }
  }

  Future<void> _token(Map<String, String> form) async {
    final response = await _http
        .post(
          Uri.https('myanimelist.net', '/v1/oauth2/token'),
          body: {'client_id': _clientId, ...form},
        )
        .timeout(const Duration(seconds: 25));
    if (response.statusCode != 200) {
      if (form['grant_type'] == 'refresh_token' &&
          response.statusCode == 400 &&
          object(jsonDecode(response.body))['error'] == 'invalid_grant') {
        await _clearSession();
      }
      throw MyAnimeListError(
        'MyAnimeList sign-in failed. Please reconnect.',
        response.statusCode,
      );
    }
    final data = jsonDecode(response.body) as Json;
    final next = {
      'access': data['access_token'] as String,
      'refresh': data['refresh_token'] ?? _session?['refresh'],
      'expires': _now + (data['expires_in'] as num? ?? 3600).toInt(),
    };
    if (form['grant_type'] == 'authorization_code') await _identity.clear();
    await _storage.write(key: _sessionKey, value: jsonEncode(next));
    _session = next;
  }

  Future<void> _clearSession() async {
    _session = null;
    generation++;
    profile = null;
    _libraries.clear();
    _loaded.clear();
    notifyListeners();
    await Future.wait([
      _storage.delete(key: _sessionKey),
      _identity.clear(),
    ]);
  }

  Future<void> disconnect() async {
    if (_disconnecting) return;
    _disconnecting = true;
    try {
      try {
        await _refreshing;
      } catch (_) {}
      await _clearSession();
    } finally {
      _disconnecting = false;
    }
  }

  // Refresh tokens rotate. Concurrent readers must share one exchange.
  Future<void> _refresh() async {
    if (_disconnecting) throw const MyAnimeListError('Signing out.');
    final token = _session?['refresh'];
    if (token == null) {
      throw const MyAnimeListError('Reconnect MyAnimeList in Accounts.');
    }
    await _token({'grant_type': 'refresh_token', 'refresh_token': token});
  }

  Future<Json> request(
    String path, {
    Map<String, String> query = const {},
    String method = 'GET',
    Map<String, String>? fields,
  }) async {
    final session = generation;
    for (var attempt = 0; attempt < 2; attempt++) {
      if (_session != null && _session!['expires'] <= _now + 45) {
        await (_refreshing ??= _refresh().whenComplete(
          () => _refreshing = null,
        ));
      }
      final token = _session?['access'];
      if (token == null || generation != session || _disconnecting) {
        throw const MyAnimeListError('Sign in to MyAnimeList in Accounts.');
      }
      final req = http.Request(
        method,
        Uri.https('api.myanimelist.net', '/v2/$path', query),
      )..followRedirects = false;
      req.headers['Authorization'] = 'Bearer $token';
      if (fields != null) req.bodyFields = fields;
      final response = await _http
          .send(req)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 25));
      if (session != generation) {
        throw const MyAnimeListError('Account changed.');
      }
      if (response.statusCode == 401 && attempt == 0) {
        if (_session?['access'] == token) {
          await (_refreshing ??= _refresh().whenComplete(
            () => _refreshing = null,
          ));
        }
        continue;
      }
      final code = response.statusCode;
      if (code < 200 || code >= 300) {
        throw MyAnimeListError(switch (code) {
          401 || 403 => 'Reconnect MyAnimeList in Accounts.',
          404 => 'This title is unavailable.',
          429 => 'MyAnimeList is busy. Try again shortly.',
          400 => 'MyAnimeList rejected this update. Check your entry.',
          _ => 'MyAnimeList request failed ($code).',
        }, code);
      }
      return response.bodyBytes.isEmpty
          ? {}
          : object(jsonDecode(utf8.decode(response.bodyBytes)));
    }
    throw const MyAnimeListError('Reconnect MyAnimeList in Accounts.');
  }

  Future<Json> user({bool refresh = false}) async {
    if (!refresh && profile != null) return profile!;
    final session = generation;
    final data = await request(
      'users/@me',
      query: {'fields': 'id,name,picture,joined_at,anime_statistics'},
    );
    if (session == generation) {
      profile = data;
      await _identity.save(
        id: data['id'],
        name: data['name'],
        picture: data['picture'],
      );
    }
    return data;
  }

  final _libraries = <bool, Future<List<Json>>>{};
  final _loaded = <bool, List<Json>>{};
  Future<List<Json>> library(bool anime, {bool refresh = false}) {
    if (refresh) {
      _libraries.remove(anime);
      _loaded.remove(anime);
    }
    return _libraries.putIfAbsent(anime, () {
      late final Future<List<Json>> pending;
      pending = _fetchLibrary(anime).then((items) {
        if (identical(_libraries[anime], pending)) _loaded[anime] = items;
        return items;
      });
      return pending;
    });
  }

  Future<List<Json>> _fetchLibrary(bool anime) async {
    final session = generation;
    final kind = anime ? 'anime' : 'manga';
    final result = <int, Json>{};
    for (int offset = 0; ;) {
      if (session != generation) {
        throw const MyAnimeListError('Account changed.');
      }
      final page = await request(
        'users/@me/${kind}list',
        query: {
          'limit': '100',
          'offset': '$offset',
          'sort': 'list_updated_at',
          'nsfw': 'true',
          'fields':
              'alternative_titles,nsfw,media_type,status,start_date,${anime ? 'num_episodes' : 'num_chapters,num_volumes'},list_status{status,score,updated_at,finish_date,${anime ? 'num_episodes_watched,is_rewatching' : 'num_chapters_read,num_volumes_read,is_rereading'}}',
        },
      );
      final batch = rows(page['data']);
      for (final row in batch) {
        final node = object(row['node']);
        if (node['id'] is int) result[node['id']] = row;
      }
      if (batch.isEmpty || page['paging']?['next'] == null) break;
      offset += batch.length;
    }
    return result.values.toList();
  }

  String _entryFields(String kind) => kind == 'anime'
      ? 'my_list_status{status,score,num_episodes_watched,is_rewatching,num_times_rewatched,comments}'
      : 'my_list_status{status,score,num_chapters_read,num_volumes_read,is_rereading,num_times_reread,comments}';

  Future<Json?> entry(String kind, int id) async {
    final data = await request(
      '$kind/$id',
      query: {'fields': _entryFields(kind)},
    );
    final entry = object(data['my_list_status']);
    return entry['status'] == null ? null : entry;
  }

  Future<Json?> save(String kind, int id, Map<String, String>? fields) async {
    final result = await request(
      '$kind/$id/my_list_status',
      method: fields == null ? 'DELETE' : 'PATCH',
      fields: fields,
    );
    final anime = kind == 'anime';
    final items = _loaded.remove(anime);
    _libraries.remove(anime);
    // Keep the server's updated ordering without paging through the whole list
    // after every increment. A newly added title needs its full node fetched.
    if (items != null) {
      final index = items.indexWhere((row) => row['node']['id'] == id);
      if (fields == null || (index >= 0 && result['status'] != null)) {
        final next = [...items];
        if (index >= 0) {
          final old = next.removeAt(index);
          if (fields != null) {
            next.insert(0, {
              ...old,
              'list_status': {...object(old['list_status']), ...result},
            });
          }
        }
        _loaded[anime] = next;
        _libraries[anime] = Future.value(next);
      }
    }
    profile = null;
    changes.value++;
    return fields == null ? null : result;
  }
}
