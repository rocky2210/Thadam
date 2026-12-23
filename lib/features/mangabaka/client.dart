import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:app_links/app_links.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:thadam/core/constants/oauth_client_ids.dart';
import 'package:thadam/features/auth/services/account_identity_cache.dart';
import 'package:url_launcher/url_launcher.dart';

typedef Json = Map<String, dynamic>;
List<Json> rows(dynamic value) =>
    value is List ? value.whereType<Json>().toList() : [];
Json object(dynamic value) => value is Json ? value : {};

class MangaBakaError implements Exception {
  final String message;
  final int? status;
  const MangaBakaError(this.message, [this.status]);
  @override
  String toString() => message;
}

String problem(Object? error) => error is MangaBakaError
    ? error.message
    : 'Could not reach MangaBaka. Please try again.';

final mangaBaka = MangaBakaClient._();

class MangaBakaClient extends ChangeNotifier {
  MangaBakaClient._();
  String get _clientId => OAuthClientIds.mangaBaka;
  static const _redirect = 'thadam://mangabaka-auth';
  static const _sessionKey = 'mangabaka.session';
  static const _pendingKey = 'mangabaka.pkce';
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(migrateWithBackup: true, resetOnError: false),
  );
  final _http = http.Client();
  final _identity = AccountIdentityCache(_storage, 'mangabaka.identity');
  Json? get identity => _identity.value;
  final stackRevisions = ValueNotifier((saved: 0, followed: 0));
  final revision = ValueNotifier<({int id, Json? changes})?>(null);

  void entryChanged(int id, Json? changes) {
    // Keep only display data in the notification. Notes stay in the editor.
    revision.value = (
      id: id,
      changes: changes == null
          ? null
          : <String, dynamic>{
              for (final key in [
                'state',
                'progress_chapter',
                'progress_volume',
                'number_of_rereads',
                'rating',
                'is_private',
                'lists',
              ])
                if (changes.containsKey(key)) key: changes[key],
            },
    );
  }

  Json? _session;
  Json? _profile;
  Future<Json>? _profileRequest;
  Future<void>? _refreshing;
  bool _exchanging = false;
  bool _disconnecting = false;
  bool waiting = false;
  String? error;
  bool get connected => _session != null;
  int generation = 0;
  int get _now => DateTime.now().millisecondsSinceEpoch ~/ 1000;

  Future<void> init() async {
    try {
      final raw = await _storage.read(key: _sessionKey);
      if (raw != null) {
        _session = jsonDecode(raw) as Json;
        await _identity.restore();
      }
    } catch (_) {
      error = 'Could not restore MangaBaka sign-in.';
    }
    // app_links delivers the startup URI as well as links received while running.
    AppLinks().uriLinkStream.listen(
      _callback,
      onError: (Object e) {
        if (waiting) _fail('Could not receive the MangaBaka callback.');
      },
    );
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
      _fail('MangaBaka sign-in is not configured.');
      return;
    }
    error = null;
    waiting = true;
    notifyListeners();
    final verifier = _random();
    final state = _random();
    try {
      await _storage.write(
        key: _pendingKey,
        value: jsonEncode({
          'state': state,
          'verifier': verifier,
          'expires': _now + 600,
        }),
      );
      final url = Uri.https('mangabaka.org', '/auth/oauth2/authorize', {
        'response_type': 'code',
        'client_id': _clientId,
        'redirect_uri': _redirect,
        'scope':
            'openid profile offline_access library.read library.write stack.read stack.write',
        'state': state,
        'code_challenge_method': 'S256',
        'code_challenge': base64Url
            .encode(sha256.convert(ascii.encode(verifier)).bytes)
            .replaceAll('=', ''),
      });
      if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
        _fail('Could not open the sign-in page.');
      }
    } catch (_) {
      _fail('Could not start MangaBaka sign-in.');
    }
  }

  Future<void> _callback(Uri uri) async {
    if (uri.scheme != 'thadam' ||
        uri.authority != 'mangabaka-auth' ||
        uri.path.isNotEmpty ||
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
          Uri.https('mangabaka.org', '/auth/oauth2/token'),
          body: {'client_id': _clientId, ...form},
        )
        .timeout(const Duration(seconds: 25));
    if (response.statusCode != 200) {
      if (form['grant_type'] == 'refresh_token' &&
          response.statusCode == 400 &&
          object(jsonDecode(response.body))['error'] == 'invalid_grant') {
        await _clearSession();
      }
      throw MangaBakaError(
        'MangaBaka sign-in failed. Please reconnect.',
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
    _profile = null;
    _profileRequest = null;
    generation++;
    revision.value = null;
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
      final refresh = _session?['refresh'];
      await _clearSession();
      if (refresh != null) {
        try {
          await _http
              .post(
                Uri.https('mangabaka.org', '/auth/oauth2/revoke'),
                body: {
                  'client_id': _clientId,
                  'token': refresh,
                  'token_type_hint': 'refresh_token',
                },
              )
              .timeout(const Duration(seconds: 8));
        } catch (_) {
          // Local sign-out still works offline.
        }
      }
    } finally {
      _disconnecting = false;
    }
  }

  // Refresh tokens rotate. Concurrent readers must share one exchange.
  Future<void> _refresh() async {
    if (_disconnecting) throw const MangaBakaError('Signing out.');
    final token = _session?['refresh'];
    if (token == null) {
      throw const MangaBakaError('Reconnect MangaBaka in Accounts.');
    }
    await _token({'grant_type': 'refresh_token', 'refresh_token': token});
  }

  Future<Json> request(
    String path, {
    Map<String, dynamic> query = const {},
    String method = 'GET',
    Json? body,
  }) async {
    final private = path.startsWith('/v2/my/') || path.startsWith('/v1/my/');
    final version = generation;
    final uri = Uri.https('api.mangabaka.org', path, query);
    for (var attempt = 0; attempt < 2; attempt++) {
      if (private && _session != null && _session!['expires'] <= _now + 45) {
        await (_refreshing ??= _refresh().whenComplete(
          () => _refreshing = null,
        ));
      }
      final token = _session?['access'];
      if (private && (generation != version || token == null)) {
        throw const MangaBakaError('Sign in to MangaBaka in Accounts.');
      }
      final req = http.Request(method, uri)..followRedirects = false;
      if (private) req.headers['Authorization'] = 'Bearer $token';
      if (body != null) {
        req.headers['Content-Type'] = 'application/json';
        req.body = jsonEncode(body);
      }
      final response = await _http
          .send(req)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 30));
      if (private && version != generation) {
        throw const MangaBakaError('MangaBaka account changed.');
      }
      final code = response.statusCode;
      if (code == 401 && private && attempt == 0) {
        if (token == _session?['access']) {
          await (_refreshing ??= _refresh().whenComplete(
            () => _refreshing = null,
          ));
        }
        continue;
      }
      if (code == 403 &&
          path.startsWith('/v2/my/stacks/votes/') &&
          response.body.contains('"stack_locked"')) {
        throw const MangaBakaError('Voting is locked for this stack.');
      }
      if (code < 200 || code >= 300) {
        throw MangaBakaError(switch (code) {
          401 || 403 => 'Reconnect MangaBaka in Accounts and grant access.',
          404 => 'This item is unavailable.',
          429 => 'MangaBaka is busy. Please retry shortly.',
          400 || 409 || 422 =>
            'MangaBaka rejected the change. Check your values and refresh.',
          _ => 'MangaBaka request failed ($code).',
        }, code);
      }
      return response.bodyBytes.isEmpty
          ? {}
          : object(jsonDecode(utf8.decode(response.bodyBytes)));
    }
    throw const MangaBakaError('Please reconnect MangaBaka.');
  }

  Future<Json> data(String path, {Json query = const {}}) async =>
      object((await request(path, query: query))['data']);

  Future<Json> user({bool refresh = false}) {
    final cached = _profile;
    if (!refresh && cached != null) return Future.value(cached);
    return _profileRequest ??= _loadProfile();
  }

  Future<Json> _loadProfile() async {
    final session = generation;
    try {
      final user = await data('/v1/my/profile');
      if (session == generation) {
        _profile = user;
        final cached = identity;
        await _saveIdentity(
          user,
          cached != null && cached['id'] == user['id']
              ? cached['bannerUrl']
              : null,
        );
      }
      return user;
    } finally {
      if (session == generation) _profileRequest = null;
    }
  }

  Future<void> _saveIdentity(Json user, String? bannerUrl) => _identity.save(
    id: user['id'],
    name: user['preferred_username'] ?? user['nickname'],
    picture: user['picture'],
    bannerUrl: bannerUrl,
  );

  Future<Json> fullProfile({bool refresh = false}) async {
    final session = generation;
    final parts = await Future.wait([
      user(refresh: refresh),
      data('/v2/my/profile'),
    ]);
    final profile = {...parts.first, ...parts.last};
    if (session == generation) {
      final banner = object(profile['banner']);
      await _saveIdentity(profile, banner['cropped_url'] ?? banner['url']);
    }
    return profile;
  }

  Future<Json?> entry(int id) async {
    try {
      return await data('/v1/my/library/$id');
    } on MangaBakaError catch (e) {
      if (e.status == 404) return null;
      rethrow;
    }
  }

  Future<List<Json>> lists() async {
    final result = <Json>[];
    for (int page = 1; ; page++) {
      final response = await request(
        '/v2/my/library/lists',
        query: {'page': '$page'},
      );
      result.addAll(rows(response['data']));
      if (response['pagination']?['next'] == null) return result;
    }
  }
}
