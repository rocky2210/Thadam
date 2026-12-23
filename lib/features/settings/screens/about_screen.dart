import 'package:flutter/material.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/theme/app_typography.dart';
import 'package:thadam/core/constants/app_constants.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: colors.background,
        surfaceTintColor: Colors.transparent,
        title: const Text('About Thadam'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 24),
          children: [
            Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppConstants.cardRadius),
                child: Image.asset(
                  'assets/images/Thadam Tracker Logo.png',
                  width: 88,
                  height: 88,
                  cacheWidth: 352,
                  excludeFromSemantics: true,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              AppConstants.appName,
              textAlign: TextAlign.center,
              style: AppTypography.display(color: colors.text, fontSize: 26),
            ),
            const SizedBox(height: 4),
            Text(
              'Version ${AppConstants.appVersion}',
              textAlign: TextAlign.center,
              style: AppTypography.sans(
                color: colors.accent,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(32, 16, 32, 8),
              child: Text(
                'Track anime and manga with AniList, MyAnimeList and MangaBaka. Use Simkl to discover movies, TV series and anime, manage watchlists and track episodes across seasons.',
                textAlign: TextAlign.center,
                style: AppTypography.sans(
                  color: colors.textMuted,
                  fontSize: 14,
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(28, 16, 28, 12),
              child: Text(
                'Additional metadata from AniList, Cinemeta, TVmaze and TMDB. Streaming availability by JustWatch. This product uses the TMDB API but is not endorsed or certified by TMDB.',
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
