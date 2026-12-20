import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:thadam/core/constants/app_constants.dart';
import 'package:thadam/features/auth/services/auth_service.dart';

/// HTTP client for the AniList GraphQL API.
class AnilistClient {
  final AuthService _auth;
  final http.Client _http;
  DateTime? _retryAt;

  AnilistClient({required AuthService authService})
    : _auth = authService,
      _http = http.Client();

  int? get viewerId => _auth.currentAccount?.id;

  /// Executes a GraphQL query/mutation and returns the data map.
  /// Throws [AnilistException] on error.
  Future<Map<String, dynamic>> query(
    String document, {
    Map<String, dynamic>? variables,
  }) async {
    if (_retryAt case final retryAt? when retryAt.isAfter(DateTime.now())) {
      throw AnilistRateLimitException(retryAt);
    }
    final token = _auth.accessToken;

    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };

    if (token != null) {
      headers['Authorization'] = 'Bearer $token';
    }

    final body = jsonEncode({
      'query': document,
      if (variables != null) 'variables': variables,
    });

    try {
      final response = await _http
          .post(
            Uri.parse(AppConstants.anilistGraphqlUrl),
            headers: headers,
            body: body,
          )
          .timeout(const Duration(seconds: AppConstants.networkTimeoutSeconds));

      if (response.statusCode == 429) _throwRateLimit(response.headers);
      final json = jsonDecode(response.body) as Map<String, dynamic>;

      if (json.containsKey('errors')) {
        final errors = json['errors'] as List;
        final error = errors.first;
        final message = error['message'] as String;
        if (error['status'].toString() == '429' ||
            message.toLowerCase().startsWith('too many requests')) {
          _throwRateLimit(response.headers);
        }
        throw AnilistException(message);
      }

      if (response.headers['x-ratelimit-remaining'] == '0') {
        final reset = _resetTime(response.headers);
        if (reset != null) _rememberRateLimit(reset);
      }
      return json['data'] as Map<String, dynamic>;
    } catch (e) {
      if (e is AnilistException) rethrow;
      throw AnilistException('Network error: $e');
    }
  }

  Never _throwRateLimit(Map<String, String> headers) {
    final now = DateTime.now();
    final retryAfter = int.tryParse(headers['retry-after'] ?? '');
    final retryAt = retryAfter != null && retryAfter >= 0
        ? now.add(Duration(seconds: retryAfter + 1))
        : _resetTime(headers) ?? now.add(const Duration(minutes: 1));
    _rememberRateLimit(retryAt);
    throw AnilistRateLimitException(_retryAt!);
  }

  DateTime? _resetTime(Map<String, String> headers) {
    final reset = int.tryParse(headers['x-ratelimit-reset'] ?? '');
    if (reset == null) return null;
    final retryAt = DateTime.fromMillisecondsSinceEpoch(reset * 1000);
    return retryAt.isAfter(DateTime.now()) ? retryAt : null;
  }

  void _rememberRateLimit(DateTime retryAt) {
    final prior = _retryAt;
    if (prior == null || retryAt.isAfter(prior)) _retryAt = retryAt;
  }
}

class AnilistException implements Exception {
  final String message;
  const AnilistException(this.message);

  @override
  String toString() => 'AnilistException: $message';
}

class AnilistRateLimitException extends AnilistException {
  const AnilistRateLimitException(this.retryAt)
    : super('AniList is temporarily limiting requests.');

  final DateTime retryAt;
}
