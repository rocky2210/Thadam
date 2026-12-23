import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:app_links/app_links.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:thadam/core/constants/app_constants.dart';
import 'package:thadam/core/constants/oauth_client_ids.dart';
import 'package:thadam/core/logging/logging_service.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/features/auth/models/stored_account.dart';

/// Result of an authentication attempt.
sealed class AuthResult {
  const AuthResult();
}

class AuthSuccess extends AuthResult {
  final StoredAccount account;
  const AuthSuccess(this.account);
}

class AuthFailure extends AuthResult {
  final String message;
  const AuthFailure(this.message);
}

class AuthNeedsCredentials extends AuthResult {
  const AuthNeedsCredentials();
}

class AuthCancelled extends AuthResult {
  const AuthCancelled();
}

/// AniList account authentication and secure session storage.
class AuthService extends ChangeNotifier {
  static final _log = LoggingService.logger;

  static const _accountsKey = 'ab_accounts_v3';
  static const _activeUserIdKey = 'ab_active_user_id';
  static const _legacyAccountsKey = 'ab_accounts_v2';
  static const _legacyTokenKey = 'ab_access_token';

  final FlutterSecureStorage _storage = const FlutterSecureStorage(
    aOptions: AndroidOptions(migrateWithBackup: true, resetOnError: false),
  );
  final AppLinks _appLinks = AppLinks();
  final http.Client _httpClient = http.Client();

  List<StoredAccount> _accounts = [];
  int? _activeUserId;
  bool _isAuthenticating = false;
  String? _currentAuthService;

  StreamSubscription<Uri>? _linkSub;
  Completer<AuthResult>? _authCompleter;

  // ─── Getters ───────────────────────────────────────────────────────────────

  bool get isAuthenticating => _isAuthenticating;
  String? get currentAuthService => _currentAuthService;

  bool get isLoggedIn => currentAccount != null;
  String? get accessToken => currentAccount?.accessToken;

  /// Returns the current active account.
  /// Prioritizes the account matching the user's selected activeProvider in Settings.
  StoredAccount? get currentAccount {
    if (_accounts.isEmpty) return null;
    final activeProviderName = SettingsManager().activeProvider.name;

    // Check if current _activeUserId belongs to the active provider
    if (_activeUserId != null) {
      final active = _accounts.where(
        (a) => a.id == _activeUserId && a.provider == activeProviderName,
      );
      if (active.isNotEmpty) return active.first;
    }

    // Otherwise find the first account for the active provider
    final providerAccounts = _accounts.where(
      (a) => a.provider == activeProviderName,
    );
    if (providerAccounts.isNotEmpty) {
      return providerAccounts.first;
    }

    return null;
  }

  List<StoredAccount> get accounts => List.unmodifiable(_accounts);

  List<StoredAccount> accountsFor(String provider) {
    return _accounts.where((a) => a.provider == provider).toList();
  }

  StoredAccount? currentAccountFor(String provider) {
    final list = accountsFor(provider);
    if (list.isEmpty) return null;
    if (_activeUserId != null) {
      final found = list.where((a) => a.id == _activeUserId);
      if (found.isNotEmpty) return found.first;
    }
    return list.first;
  }

  bool isLoggedInFor(String provider) => accountsFor(provider).isNotEmpty;

  // ─── Lifecycle & Storage ───────────────────────────────────────────────────

  /// Restores saved accounts and active session from secure storage on startup.
  Future<void> restoreSession() async {
    try {
      var rawAccounts = await _storage.read(key: _accountsKey);
      rawAccounts ??= await _storage.read(key: _legacyAccountsKey);
      final activeIdStr = await _storage.read(key: _activeUserIdKey);

      if (rawAccounts != null && rawAccounts.isNotEmpty) {
        _accounts = StoredAccount.decodeList(
          rawAccounts,
        ).where((account) => account.provider == 'anilist').toList();
        if (activeIdStr != null) {
          _activeUserId = int.tryParse(activeIdStr);
        }
        await _persistAccounts();
        await _storage.delete(key: _legacyAccountsKey);
        await _storage.delete(key: _legacyTokenKey);
      } else {
        // Migrate legacy stored token
        final legacyToken = await _storage.read(key: _legacyTokenKey);
        if (legacyToken != null && legacyToken.isNotEmpty) {
          _log.info('Found legacy token, migrating account...');
          final viewer = await _fetchViewer(legacyToken);
          if (viewer != null) {
            final acc = StoredAccount(
              id: viewer['id'] as int,
              provider: 'anilist',
              name: viewer['name'] as String? ?? 'AniList User',
              avatarUrl: viewer['avatar']?['large'] as String?,
              bannerUrl: viewer['bannerImage'] as String?,
              accessToken: legacyToken,
              createdAt: DateTime.now(),
            );
            _accounts = [acc];
            _activeUserId = acc.id;
            await _persistAccounts();
          }
        }
      }
      notifyListeners();
    } catch (e) {
      _log.warning('Failed to restore auth session: $e');
    }
  }

  /// Switches active account to [userId].
  Future<bool> switchAccount(int userId) async {
    final match = _accounts.where((a) => a.id == userId);
    if (match.isEmpty) return false;
    _activeUserId = userId;
    await _storage.write(key: _activeUserIdKey, value: userId.toString());
    notifyListeners();
    return true;
  }

  /// Removes an account by userId.
  Future<void> removeAccount(int userId) async {
    _accounts.removeWhere((a) => a.id == userId);
    if (_activeUserId == userId) {
      _activeUserId = _accounts.isNotEmpty ? _accounts.first.id : null;
      if (_activeUserId != null) {
        await _storage.write(
          key: _activeUserIdKey,
          value: _activeUserId.toString(),
        );
      } else {
        await _storage.delete(key: _activeUserIdKey);
      }
    }
    await _persistAccounts();
    notifyListeners();
  }

  /// Logs out of the current active account.
  Future<void> logout() async {
    cancelLogin();
    _accounts.clear();
    _activeUserId = null;
    notifyListeners();
    await _persistAccounts();
    await _storage.delete(key: _legacyTokenKey);
    await _storage.delete(key: _legacyAccountsKey);
  }

  // ─── AniList Flow ──────────────────────────────────────────────────────────

  Future<AuthResult> login() async {
    if (_isAuthenticating && _authCompleter != null) {
      return _authCompleter!.future;
    }

    final clientId = OAuthClientIds.aniList.trim();
    if (clientId.isEmpty || clientId == 'YOUR_ANILIST_CLIENT_ID') {
      _log.warning('AniList client_id not configured');
      return const AuthNeedsCredentials();
    }

    _isAuthenticating = true;
    _currentAuthService = 'anilist';
    notifyListeners();

    _authCompleter = Completer<AuthResult>();

    try {
      await _setupDeepLinkListener();

      final authUri = Uri(
        scheme: 'https',
        host: 'anilist.co',
        path: '/api/v2/oauth/authorize',
        queryParameters: {'client_id': clientId, 'response_type': 'token'},
      );

      _log.info('Opening AniList authorization: $authUri');
      final launched = await _openBrowser(authUri);
      if (!launched) {
        _finishAuth(
          const AuthFailure(
            'Could not open browser for AniList authorization.',
          ),
        );
      }

      return await _authCompleter!.future.timeout(
        const Duration(minutes: 5),
        onTimeout: () {
          _finishAuth(const AuthCancelled());
          return const AuthCancelled();
        },
      );
    } catch (e) {
      _log.warning('Login error: $e');
      _finishAuth(AuthFailure('Authentication error: $e'));
      return AuthFailure('$e');
    } finally {
      _isAuthenticating = false;
      _currentAuthService = null;
      notifyListeners();
    }
  }

  Future<AuthResult> loginWithToken(String token) async {
    final cleanToken = token.trim();
    if (cleanToken.isEmpty) {
      return const AuthFailure('Token cannot be empty.');
    }

    try {
      final viewer = await _fetchViewer(cleanToken);
      if (viewer == null) {
        return const AuthFailure('Invalid or expired AniList token.');
      }

      final newAccount = StoredAccount(
        id: viewer['id'] as int,
        provider: 'anilist',
        name: viewer['name'] as String? ?? 'AniList User',
        avatarUrl: viewer['avatar']?['large'] as String?,
        bannerUrl: viewer['bannerImage'] as String?,
        accessToken: cleanToken,
        createdAt: DateTime.now(),
      );

      await _saveAccount(newAccount);
      _log.info('Connected AniList account via token: ${newAccount.name}');
      return AuthSuccess(newAccount);
    } catch (e) {
      return AuthFailure('Failed to connect: $e');
    }
  }

  // ─── Helper Methods ────────────────────────────────────────────────────────

  Future<void> _saveAccount(StoredAccount account) async {
    _accounts.removeWhere(
      (a) => a.id == account.id && a.provider == account.provider,
    );
    _accounts.insert(0, account);
    _activeUserId = account.id;
    await _persistAccounts();
    notifyListeners();
  }

  Future<bool> _openBrowser(Uri uri) async {
    bool launched = false;
    try {
      launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!launched) {
      try {
        launched = await launchUrl(uri, mode: LaunchMode.inAppBrowserView);
      } catch (_) {}
    }
    return launched;
  }

  Future<void> _setupDeepLinkListener() async {
    await _linkSub?.cancel();
    _linkSub = _appLinks.uriLinkStream.listen(
      _handleRedirectUri,
      onError: (err) {
        _log.warning('Deep link stream error: $err');
        _finishAuth(AuthFailure('Redirect error: $err'));
      },
    );

    _appLinks.getInitialLink().then((initialUri) {
      if (initialUri != null && _isAuthenticating) {
        _handleRedirectUri(initialUri);
      }
    });
  }

  void cancelLogin() {
    if (_isAuthenticating) {
      _finishAuth(const AuthCancelled());
      _isAuthenticating = false;
      _currentAuthService = null;
      notifyListeners();
    }
  }

  void _finishAuth(AuthResult result) {
    if (_authCompleter != null && !_authCompleter!.isCompleted) {
      _authCompleter!.complete(result);
    }
    _linkSub?.cancel();
    _linkSub = null;
    try {
      closeInAppWebView();
    } catch (_) {}
  }

  Future<void> _handleRedirectUri(Uri uri) async {
    if (!_isAuthenticating) return;
    if ((uri.scheme != 'thadam' && uri.scheme != 'anibaka') ||
        uri.host != 'auth')
      return;

    // Each provider validates its own state before exchanging a code.
    // MyAnimeList returns an authorization code on the same Android callback.
    if (uri.scheme == 'thadam' &&
        RegExp(r'^(mal|simkl)-').hasMatch(uri.queryParameters['state'] ?? '')) {
      return;
    }

    if (uri.scheme == 'anibaka' || uri.scheme == 'thadam') {
      final error = uri.queryParameters['error'];
      if (error != null) {
        final desc = uri.queryParameters['error_description'] ?? error;
        _finishAuth(AuthFailure(desc));
        return;
      }

      String? token;
      if (uri.fragment.isNotEmpty) {
        final fragParams = Uri.splitQueryString(uri.fragment);
        token = fragParams['access_token'];
      }
      token ??= uri.queryParameters['access_token'];

      if (token == null || token.isEmpty) {
        _finishAuth(const AuthFailure('No access token received.'));
        return;
      }

      final attempt = _authCompleter;
      final viewer = await _fetchViewer(token);
      if (!_isAuthenticating ||
          attempt != _authCompleter ||
          attempt?.isCompleted == true)
        return;
      if (viewer == null) {
        _finishAuth(const AuthFailure('Could not verify AniList account.'));
        return;
      }

      final newAccount = StoredAccount(
        id: viewer['id'] as int,
        provider: 'anilist',
        name: viewer['name'] as String? ?? 'AniList User',
        avatarUrl: viewer['avatar']?['large'] as String?,
        bannerUrl: viewer['bannerImage'] as String?,
        accessToken: token,
        createdAt: DateTime.now(),
      );

      await _saveAccount(newAccount);
      _finishAuth(AuthSuccess(newAccount));
    }
  }

  Future<Map<String, dynamic>?> _fetchViewer(String token) async {
    const query = r'''
      query {
        Viewer {
          id
          name
          avatar {
            large
            medium
          }
          bannerImage
        }
      }
    ''';

    try {
      final response = await _httpClient
          .post(
            Uri.parse(AppConstants.anilistGraphqlUrl),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({'query': query}),
          )
          .timeout(const Duration(seconds: 20));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return data['data']?['Viewer'] as Map<String, dynamic>?;
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  Future<void> _persistAccounts() async {
    await _storage.write(
      key: _accountsKey,
      value: StoredAccount.encodeList(_accounts),
    );
    if (_activeUserId != null) {
      await _storage.write(
        key: _activeUserIdKey,
        value: _activeUserId.toString(),
      );
    } else {
      await _storage.delete(key: _activeUserIdKey);
    }
  }
}
