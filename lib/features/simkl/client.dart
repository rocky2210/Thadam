import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:path_provider/path_provider.dart';
import 'package:thadam/core/constants/app_constants.dart';
import 'package:app_links/app_links.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'package:thadam/core/constants/oauth_client_ids.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/core/settings/settings_enums.dart';
import 'package:thadam/features/home/models/home_models.dart';

part 'models.dart';
part 'library.dart';

final simkl = SimklClient();

class SimklClient extends ChangeNotifier with _Library {
  static const _storage = FlutterSecureStorage();
  static const _sessionKey = 'simkl.session';
  static const _pendingKey = 'simkl.pending';
  static const _redirect = 'thadam://auth';
  String get _id => OAuthClientIds.simkl;
  Json _session = {};
  @override
  bool get connected => _session['access_token'] != null;
  String? get name => _session['name'];
  String? get avatar => _session['avatar'];
  bool waiting = false;
  String? error;
  @override
  int generation = 0;
  bool _exchanging = false;
  Future<void> _queue = Future.value();
  DateTime _nextWrite = DateTime(2000);
  final _files = <String, ({DateTime expires, Future<dynamic> data})>{};

  Future<void> init() async {
    try {
      _session = jsonDecode(await _storage.read(key: _sessionKey) ?? '{}');
    } catch (_) {
      error = 'Unable to restore Simkl sign-in.';
    }
    AppLinks().uriLinkStream.listen(_callback, onError: (Object _) {});
    try {
      final initial = await AppLinks().getInitialLink();
      if (initial != null) unawaited(_callback(initial));
    } catch (_) {}
  }

  Future<void> signIn({bool legacy = false}) async {
    if (_exchanging || connected) return;
    error = null;
    waiting = true;
    notifyListeners();
    try {
      if (_id.isEmpty) throw StateError('Missing client ID');
      final rng = Random.secure();
      String nonce() => base64Url
          .encode(List.generate(32, (_) => rng.nextInt(256)))
          .replaceAll('=', '');
      final state = 'simkl-${nonce()}';
      final verifier = nonce();
      await _storage.write(
        key: _pendingKey,
        value: jsonEncode({
          'state': state,
          'verifier': verifier,
          'legacy': legacy,
          'time': DateTime.now().millisecondsSinceEpoch,
        }),
      );
      final url = Uri.https(
        'simkl.com',
        legacy ? '/oauth/authorize' : '/oauth2/authorize',
        {
          'client_id': _id,
          'redirect_uri': _redirect,
          'response_type': 'code',
          if (!legacy) 'scope': 'media:read media:write',
          'state': state,
          'code_challenge_method': 'S256',
          'code_challenge': base64Url
              .encode(sha256.convert(ascii.encode(verifier)).bytes)
              .replaceAll('=', ''),
        },
      );
      if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
        throw StateError('Browser');
      }
    } catch (_) {
      error = _id.isEmpty
          ? 'Set SIMKL_CLIENT_ID in .env and rebuild.'
          : 'Unable to open Simkl sign-in.';
      waiting = false;
      notifyListeners();
    }
  }

  Future<Json> _token(Map<String, String> fields, {bool legacy = false}) async {
    final res = await http
        .post(
          Uri.https('api.simkl.com', legacy ? '/oauth/token' : '/oauth2/token'),
          headers: {'User-Agent': 'thadam/${AppConstants.appVersion}'},
          body: {'client_id': _id, ...fields},
        )
        .timeout(const Duration(seconds: 25));
    final Json data = jsonDecode(res.body);
    if (res.statusCode != 200 ||
        data['access_token'] == null ||
        (!legacy &&
            fields['grant_type'] == 'authorization_code' &&
            !(data['scope'] ?? '').split(' ').contains('media:write'))) {
      throw StateError('Authorization failed');
    }
    return {
      ...data,
      'expiry':
          DateTime.now().millisecondsSinceEpoch +
          (integer(data['expires_in']) ?? 604800) * 1000,
    };
  }

  Future<void> _callback(Uri uri) async {
    final p = uri.queryParameters;
    if (uri.scheme != 'thadam' ||
        uri.authority != 'auth' ||
        uri.path.isNotEmpty ||
        !(p['state'] ?? '').startsWith('simkl-') ||
        _exchanging ||
        connected) {
      return;
    }
    _exchanging = true;
    try {
      final Json pending = jsonDecode(
        await _storage.read(key: _pendingKey) ?? '{}',
      );
      if (pending['state'] != p['state']) return;
      final legacy = pending['legacy'] == true;
      await _storage.delete(key: _pendingKey);
      if ((!legacy && p['iss'] != 'https://simkl.com') ||
          p['code'] == null ||
          DateTime.now().millisecondsSinceEpoch - (pending['time'] as int) >
              900000) {
        throw StateError('Invalid callback');
      }
      final token = await _token({
        'code': p['code']!,
        'redirect_uri': _redirect,
        'code_verifier': pending['verifier'],
        'grant_type': 'authorization_code',
      }, legacy: legacy);
      await _storage.write(key: _sessionKey, value: jsonEncode(token));
      _session = token;
      generation++;
      error = null;
      await profile();
    } catch (_) {
      error = 'Could not complete Simkl sign-in. Please try again.';
    } finally {
      _exchanging = false;
      waiting = false;
      notifyListeners();
    }
  }

  @override
  Future<File?> _cache() async {
    final id = integer(_session['id']);
    if (id == null) return null;
    return File(
      '${(await getApplicationCacheDirectory()).path}/simkl-$id.json',
    );
  }

  Future<void> profile() async {
    if (!connected) return;
    final epoch = generation;
    final Json data = await request('/users/settings', auth: true);
    if (generation != epoch) return;
    _session.addAll({
      'name': data['user']?['name'],
      'avatar': data['user']?['avatar'],
      'id': data['account']?['id'],
    });
    await _storage.write(key: _sessionKey, value: jsonEncode(_session));
    notifyListeners();
  }

  Future<void> disconnect() async {
    final cache = _cache();
    generation++;
    _session = {};
    error = null;
    resetLibrary();

    notifyListeners();
    await _storage.delete(key: _sessionKey);
    await _storage.delete(key: _pendingKey);
    try {
      final file = await cache;
      if (file != null && await file.exists()) await file.delete();
    } on FileSystemException {
      /* Credentials have already been removed. */
    }
  }

  // Serialize requests, including refresh, so a rotating token is used once.
  @override
  Future<dynamic> request(
    String path, {
    Map<String, String> query = const {},
    Json? body,
    bool auth = false,
    bool file = false,
  }) {
    final epoch = generation;
    void checkSession() {
      if (epoch != generation || (auth && !connected)) {
        throw StateError('Account changed');
      }
    }

    final result = _queue.then((_) async {
      if (!file) checkSession();
      if (_id.isEmpty) throw StateError('Missing SIMKL_CLIENT_ID');
      if (!file &&
          connected &&
          DateTime.now().millisecondsSinceEpoch + 60000 >= _session['expiry']) {
        final refresh = _session['refresh_token'];
        if (refresh == null) throw StateError('Reconnect Simkl');
        final token = await _token({
          'grant_type': 'refresh_token',
          'refresh_token': refresh,
        });
        checkSession();
        _session.addAll(token);
        await _storage.write(key: _sessionKey, value: jsonEncode(_session));
      }
      final url = Uri.https(file ? 'data.simkl.in' : 'api.simkl.com', path, {
        'client_id': _id,
        'app-name': 'thadam',
        'app-version': AppConstants.appVersion,
        ...query,
      });
      final headers = {
        'User-Agent': 'thadam/${AppConstants.appVersion}',
        'Accept': 'application/json',
        if (!file && connected)
          'Authorization': 'Bearer ${_session['access_token']}',
        if (body != null) 'Content-Type': 'application/json',
      };
      if (body != null) {
        await Future<void>.delayed(_nextWrite.difference(DateTime.now()));
      }
      if (!file) checkSession();
      if (body != null) {
        _nextWrite = DateTime.now().add(const Duration(milliseconds: 1050));
      }
      final res =
          await (body == null
                  ? http.get(url, headers: headers)
                  : http.post(url, headers: headers, body: jsonEncode(body)))
              .timeout(const Duration(seconds: 25));
      if (!file) checkSession();
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw StateError('Simkl HTTP ${res.statusCode}');
      }
      final data = jsonDecode(utf8.decode(res.bodyBytes));
      if (body != null &&
          data['errors'] is List &&
          (data['errors'] as List).isNotEmpty) {
        throw StateError('Simkl rejected the update');
      }
      if (body != null &&
          data['not_found'] is Map &&
          (data['not_found'] as Map).values.any(
            (v) => v is List && v.isNotEmpty,
          )) {
        throw StateError('Item not found');
      }
      return data;
    });
    _queue = result
        .then<void>((_) {}, onError: (Object _) {})
        .whenComplete(
          () => Future<void>.delayed(const Duration(milliseconds: 110)),
        );
    return result;
  }

  Future<dynamic> _file(String path) {
    final cached = _files[path];
    if (cached != null && cached.expires.isAfter(DateTime.now())) {
      return cached.data;
    }
    _files.removeWhere((_, v) => v.expires.isBefore(DateTime.now()));
    if (_files.length >= 16) _files.remove(_files.keys.first);
    final data = request(path, file: true).catchError((Object e) {
      _files.remove(path);
      throw e;
    });
    _files[path] = (
      expires: DateTime.now().add(
        Duration(
          hours: path.contains('today')
              ? 1
              : path.contains('calendar')
              ? 6
              : 24,
        ),
      ),
      data: data,
    );
    return data;
  }

  Future<List<TitleData>> catalog(
    Kind kind,
    String period,
    String search,
  ) async {
    final data = search.isEmpty
        ? await _file('/discover/trending/${kind.name}/${period}_100.json')
        : await request(
            '/search/${kind.slug}',
            query: {'q': search, 'extended': 'full', 'limit': '50'},
          );
    return rows(
      data is Map ? data[kind.name] ?? data[kind.slug] : data,
    ).map((v) => TitleData(kind, v)).where((t) => t.id > 0).toList();
  }

  Future<List<TitleData>> calendar(
    Kind kind,
    DateTime day, {
    bool refresh = false,
  }) async {
    final path =
        '/calendar/v2/${day.year}/${day.month}/${kind == Kind.movies ? 'movie_release' : kind.name}.json';
    if (refresh) _files.remove(path);
    final Json data = await _file(path);
    return [
      for (final event in rows(data['calendar']))
        if (data['metadata']['${event['simkl_id']}'] != null)
          TitleData(kind, {
            ...data['metadata']['${event['simkl_id']}'],
            ...event,
          }),
    ];
  }

  final _animation = <(Kind, int), bool>{};

  bool? isAnimated(TitleData t) {
    if (t.genres.isEmpty) return _animation[(t.kind, t.id)];
    return t.genres.any((genre) => genre.trim().toLowerCase() == 'animation');
  }

  Future<TitleData> details(TitleData t) async {
    final Json data = await request(
      '/${t.kind.name}/${t.id}',
      query: {'extended': 'full'},
    );
    final result = TitleData(t.kind, {...t.raw, ...data});
    if (t.kind != Kind.anime && result.genres.isNotEmpty) {
      _animation[(t.kind, t.id)] = isAnimated(result)!;
    }
    return result;
  }

  final _episodeCache =
      <(Kind, int), ({DateTime until, Future<List<Episode>> data})>{};

  Future<List<Episode>> episodes(TitleData t) {
    final key = (t.kind, t.id);
    final old = _episodeCache[key];
    if (old != null && old.until.isAfter(DateTime.now())) return old.data;
    if (_episodeCache.length >= 32) {
      _episodeCache.remove(_episodeCache.keys.first);
    }
    final result = _episodes(t).catchError((Object e) {
      _episodeCache.remove(key);
      throw e;
    });
    _episodeCache[key] = (
      until: DateTime.now().add(const Duration(minutes: 10)),
      data: result,
    );
    return result;
  }

  Future<List<Episode>> _episodes(TitleData t) async {
    final data = await request('/${t.kind.name}/episodes/${t.id}');
    return rows(data)
        .map(Episode.new)
        .where(
          (e) => e.key.$1 > 0 && e.key.$2 > 0 && e.raw['type'] != 'special',
        )
        .toList()
      ..sort(
        (a, b) => a.key.$1 == b.key.$1
            ? a.key.$2.compareTo(b.key.$2)
            : a.key.$1.compareTo(b.key.$1),
      );
  }
}
