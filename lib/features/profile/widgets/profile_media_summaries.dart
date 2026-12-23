import 'package:thadam/core/constants/app_constants.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/theme/app_typography.dart';
import 'package:thadam/features/profile/models/user_profile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

class ProfileMediaSummaries extends StatelessWidget {
  const ProfileMediaSummaries({super.key, required this.profile});

  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    final format = MaterialLocalizations.of(context).formatDecimal;
    return Column(
      children: [
        ProfileMediaSummaryCard(
          title: 'Anime',
          icon: LucideIcons.film,
          count: profile.animeCount,
          mean: profile.meanScore,
          metrics: [
            ('Episodes', format(profile.episodesWatched)),
            ('Watch time', '${profile.daysWatched} d'),
            (
              'Std. dev.',
              _deviation(profile.meanScore, profile.animeScoreDeviation),
            ),
          ],
        ),
        if (context.thadamColors.minimal)
          Divider(color: context.thadamColors.border, height: 12, thickness: .5)
        else
          const SizedBox(height: 12),
        ProfileMediaSummaryCard(
          title: 'Manga',
          icon: LucideIcons.book_open,
          count: profile.mangaCount,
          mean: profile.mangaMeanScore,
          metrics: [
            ('Chapters', format(profile.chaptersRead)),
            ('Volumes', format(profile.volumesRead)),
            (
              'Std. dev.',
              _deviation(profile.mangaMeanScore, profile.mangaScoreDeviation),
            ),
          ],
        ),
      ],
    );
  }

  static String _deviation(double? mean, double? deviation) =>
      mean == null || mean <= 0 || deviation == null
      ? '—'
      : (deviation / 10).toStringAsFixed(1);
}

class ProfileMediaSummaryCard extends StatelessWidget {
  const ProfileMediaSummaryCard({
    super.key,
    required this.title,
    required this.icon,
    required this.count,
    required this.mean,
    required this.metrics,
    this.scoreFallback,
  });

  final String title;
  final IconData icon;
  final int count;
  final double? mean;
  final Widget? scoreFallback;
  final List<(String, String)> metrics;

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    final titleCount = MaterialLocalizations.of(context).formatDecimal(count);
    final score = (mean ?? 0) > 0 ? mean! / 10 : null;
    return Material(
      color: colors.minimal ? Colors.transparent : colors.surface,
      shape: colors.minimal
          ? const RoundedRectangleBorder()
          : RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppConstants.cardRadius),
              side: BorderSide(color: colors.border),
            ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: colors.minimal
            ? const EdgeInsets.symmetric(vertical: 10)
            : const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (!colors.minimal) ...[
                  Icon(icon, color: colors.accent, size: 18),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Text(
                    title,
                    style: AppTypography.sans(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: colors.text,
                    ),
                  ),
                ),
                Text(
                  count == 1 ? '1 title' : '$titleCount titles',
                  style: AppTypography.sans(
                    fontSize: 12,
                    color: colors.accent,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (score == null && scoreFallback != null)
              scoreFallback!
            else ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Mean score',
                      style: AppTypography.sans(
                        fontSize: 12,
                        color: colors.textMuted,
                      ),
                    ),
                  ),
                  Text(
                    score == null ? '—' : '${score.toStringAsFixed(1)} / 10',
                    style: AppTypography.sans(
                      fontSize: 12,
                      color: colors.star,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              if (!colors.minimal) ...[
                const SizedBox(height: 6),
                LinearProgressIndicator(
                  value: ((score ?? 0) / 10).clamp(0.0, 1.0),
                  color: colors.star,
                  backgroundColor: colors.surfaceRaised,
                  borderRadius: BorderRadius.circular(4),
                  minHeight: 4,
                  semanticsLabel: 'Mean score',
                ),
                const SizedBox(height: 10),
                Divider(height: 1, color: colors.border),
              ],
            ],
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (label, value) in metrics)
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          value,
                          textAlign: TextAlign.center,
                          style: AppTypography.sans(
                            fontSize: 14,
                            color: colors.text,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          label,
                          textAlign: TextAlign.center,
                          style: AppTypography.sans(
                            fontSize: 12,
                            color: colors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
