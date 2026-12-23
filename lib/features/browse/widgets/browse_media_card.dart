import 'package:thadam/features/streaming/widgets/streaming_service_badges.dart';
import 'package:flutter/material.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/core/settings/settings_enums.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/theme/app_typography.dart';
import 'package:thadam/core/motion/app_motion.dart';
import 'package:thadam/core/widgets/design/thadam_media_image.dart';
import 'package:thadam/features/home/models/home_models.dart';

class BrowseMediaCard extends StatelessWidget {
  final MediaItem item;
  final bool browse;
  final VoidCallback? onTap;
  final String? listStatus;
  final String? countLabel;

  const BrowseMediaCard({
    super.key,
    required this.item,
    this.browse = false,
    this.onTap,
    this.listStatus,
    this.countLabel,
  });

  static double titleHeight(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(12) * 2.6;
  static bool _coverOnly(BuildContext context) =>
      context.thadamColors.minimal &&
      SettingsManager().resolvedBrowseListStyle == AppListStyle.coverOnlyGrid;

  static double captionExtent(BuildContext context) =>
      _coverOnly(context) ? 0 : titleGap + titleHeight(context);

  static const posterRatio = .66;
  static const titleGap = 6.0;

  Widget _badge(Widget child) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
    decoration: BoxDecoration(
      color: Colors.black.withValues(alpha: .72),
      borderRadius: BorderRadius.circular(8),
    ),
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    final settings = SettingsManager();
    final showScore =
        !colors.minimal || (browse && settings.minimalBrowseScores);
    final showStatus =
        !colors.minimal || (browse && settings.minimalBrowseStatus);
    final status = listStatus ?? item.userStatus;
    final libraryStatus =
        listStatus != null || (colors.minimal && browse && showStatus);
    final isManga = item.type == 'MANGA';
    final statusBadge = switch (status) {
      'COMPLETED' => (LucideIcons.circle_check, 'Completed'),
      'PLANNING' => (LucideIcons.clock, 'Planning'),
      'CURRENT' => (LucideIcons.play, isManga ? 'Reading' : 'Watching'),
      'PAUSED' when libraryStatus => (LucideIcons.pause, 'On hold'),
      'DROPPED' when libraryStatus => (LucideIcons.x, 'Dropped'),
      'REPEATING' when libraryStatus => (
        LucideIcons.repeat_2,
        isManga ? 'Rereading' : 'Rewatching',
      ),
      _ => null,
    };
    final bottomLabel = countLabel ?? item.format?.replaceAll('_', ' ');
    final score = item.averageScore == null ? null : item.averageScore! / 10;
    final scoreLabel = score == null
        ? ''
        : score == score.roundToDouble()
        ? score.toStringAsFixed(0)
        : score.toStringAsFixed(1);
    return ThadamTappable(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(colors.minimal ? 7 : 12),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      return ThadamMediaImage(
                        isAdult: item.isAdult,
                        imageUrl: item.coverImage,
                        fit: BoxFit.cover,
                        memCacheWidth:
                            (constraints.maxWidth *
                                    MediaQuery.devicePixelRatioOf(context))
                                .ceil(),
                        fadeInDuration: Duration.zero,
                        fadeOutDuration: Duration.zero,
                        placeholder: (_, _) =>
                            ColoredBox(color: colors.surfaceRaised),
                        errorWidget: (_, _, _) => ColoredBox(
                          color: colors.surfaceRaised,
                          child: Icon(
                            LucideIcons.image_off,
                            color: colors.textMuted,
                          ),
                        ),
                      );
                    },
                  ),
                  if (showStatus && statusBadge != null)
                    Positioned(
                      top: 7,
                      left: 7,
                      child: Tooltip(
                        message: statusBadge.$2,
                        child: _badge(
                          Icon(statusBadge.$1, size: 14, color: Colors.white),
                        ),
                      ),
                    ),
                  if (showScore && score != null && score > 0)
                    Positioned(
                      top: colors.minimal ? null : 7,
                      bottom: colors.minimal ? 5 : null,
                      right: 7,
                      child: _badge(
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              LucideIcons.star,
                              size: 12,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              scoreLabel,
                              style: AppTypography.sans(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (!colors.minimal && item.streamingServices.isNotEmpty)
                    Positioned(
                      right: 7,
                      bottom: 7,
                      child: StreamingServiceBadges(
                        services: item.streamingServices,
                      ),
                    ),
                  if (!colors.minimal && bottomLabel != null)
                    Positioned(
                      bottom: 7,
                      left: 7,
                      child: _badge(
                        Text(
                          bottomLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.sans(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (!browse || !_coverOnly(context)) ...[
            const SizedBox(height: titleGap),
            SizedBox(
              height: titleHeight(context),
              child: Text(
                item.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.sans(
                  color: colors.text,
                  fontSize: 12,
                  height: 1.3,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
