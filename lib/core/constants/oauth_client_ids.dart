import 'package:flutter/services.dart';

abstract final class OAuthClientIds {
  static const _channel = MethodChannel('dev.thadam.client/oauth');
  static Map<String, String> _android = const {};

  static Future<void> init() async {
    try {
      _android =
          await _channel.invokeMapMethod<String, String>('clientIds') ??
          const {};
    } on MissingPluginException {
      // Other platforms use --dart-define-from-file=.env.
    } on PlatformException {
      // Keep the app usable without sign-in if Android configuration fails.
    }
  }

  static String get tmdb {
    const key = 'TMDB_API_KEY';
    const id = String.fromEnvironment(key);
    return id.isEmpty ? _android[key] ?? '' : id;
  }

  static String get simkl {
    const key = 'SIMKL_CLIENT_ID';
    const id = String.fromEnvironment(key);
    return id.isEmpty ? _android[key] ?? '' : id;
  }

  static String get aniList {
    const key = 'ANILIST_CLIENT_ID';
    const id = String.fromEnvironment(key);
    return id.isEmpty ? _android[key] ?? '' : id;
  }

  static String get mangaBaka {
    const key = 'MANGABAKA_CLIENT_ID';
    const id = String.fromEnvironment(key);
    return id.isEmpty ? _android[key] ?? '' : id;
  }

  static String get myAnimeList {
    const key = 'MAL_CLIENT_ID';
    const id = String.fromEnvironment(key);
    return id.isEmpty ? _android[key] ?? '' : id;
  }
}
