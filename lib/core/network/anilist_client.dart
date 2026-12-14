import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:thadam/core/constants/app_constants.dart';
import 'package:thadam/features/auth/services/auth_service.dart';

/// HTTP client for the AniList GraphQL API.
class AnilistClient {
  final AuthService _auth;
  final http.Client _http;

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

      final json = jsonDecode(response.body) as Map<String, dynamic>;

      if (json.containsKey('errors')) {
        final errors = json['errors'] as List;
        throw AnilistException(errors.first['message'] as String);
      }

      return json['data'] as Map<String, dynamic>;
    } catch (e) {
      if (e is AnilistException) rethrow;
      throw AnilistException('Network error: $e');
    }
  }
}

class AnilistException implements Exception {
  final String message;
  const AnilistException(this.message);

  @override
  String toString() => 'AnilistException: $message';
}
