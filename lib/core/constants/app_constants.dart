import 'package:flutter/material.dart';

/// Global app-level constants for Thadam.
class AppConstants {
  AppConstants._();

  static const String appName = 'Thadam';
  static const String appVersion = '2.0.0';

  // AniList GraphQL endpoint
  static const String anilistGraphqlUrl = 'https://graphql.anilist.co';

  // AniList OAuth
  static const String anilistClientId = '53696';

  // Timing
  static const int networkTimeoutSeconds = 30;
  static const Duration debounceDelay = Duration(milliseconds: 400);

  // Layout
  static const double cardRadius = 20.0;
  static const double largeRadius = 24.0;
  static const double denseRadius = 14.0;
  static const double pillRadius = 999.0;

  // Navigator
  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();
}
