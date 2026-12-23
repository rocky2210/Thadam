import 'package:flutter/material.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/core/settings/settings_enums.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/theme/app_typography.dart';
import 'package:thadam/core/motion/app_motion.dart';
import 'package:thadam/core/constants/app_constants.dart';
import 'package:thadam/core/widgets/design/thadam_media_image.dart';
import 'package:thadam/features/streaming/widgets/streaming_service_badges.dart';
import 'package:thadam/features/home/models/home_models.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

class BrowseListRow extends StatelessWidget {
  final MediaItem item;
  final VoidCallback onTap;

  final String? listStatus;
  final bool browse;
  const BrowseListRow({
    super.key,
    this.listStatus,
    this.browse = false,
    required this.item,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    final status = listStatus ?? item.userStatus;
    final settings = SettingsManager();
    final (width, height) = colors.minimal && browse
        ? switch (settings.resolvedBrowseListStyle) {
            AppListStyle.minimalList => (40.0, 50.0),
            AppListStyle.comfortable => (72.0, 98.0),
            _ => (56.0, 68.0),
          }
        : (58.0, 82.0);
    return ThadamTappable(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: colors.minimal
            ? const EdgeInsets.symmetric(vertical: 6)
            : const EdgeInsets.all(10),
        decoration: colors.minimal
            ? BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: colors.border, width: .5),
                ),
              )
            : BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(AppConstants.cardRadius),
                border: Border.all(color: colors.border),
              ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: ThadamMediaImage(
                isAdult: item.isAdult,
                imageUrl: item.coverImage,
                width: width,
                height: height,
                memCacheWidth: (width * MediaQuery.devicePixelRatioOf(context))
                    .ceil(),
                fadeInDuration: Duration.zero,
                fadeOutDuration: Duration.zero,
                fit: BoxFit.cover,
                errorWidget: (_, _, _) => Container(
                  width: width,
                  height: height,
                  color: colors.surfaceRaised,
                  child: Icon(LucideIcons.image_off, color: colors.textMuted),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.sans(
                      color: colors.text,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (colors.minimal)
                    Text(
                      [
                        if (item.format != null)
                          item.format!.replaceAll('_', ' '),
                        if (item.status != null)
                          item.status!.replaceAll('_', ' '),
                        if (browse &&
                            settings.minimalBrowseScores &&
                            (item.averageScore ?? 0) > 0)
                          '★ ${(item.averageScore! / 10).toStringAsFixed(1)}',
                        if (browse &&
                            settings.minimalBrowseStatus &&
                            status != null &&
                            status.isNotEmpty)
                          switch (status) {
                            'CURRENT' =>
                              item.type == 'MANGA' ? 'Reading' : 'Watching',
                            'REPEATING' =>
                              item.type == 'MANGA' ? 'Rereading' : 'Rewatching',
                            _ => status[0] + status.substring(1).toLowerCase(),
                          },
                      ].join(' · '),
                      style: AppTypography.sans(
                        color: colors.textMuted,
                        fontSize: 13,
                      ),
                    )
                  else
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (item.format != null)
                          _miniBadge(
                            context,
                            item.format!.replaceAll('_', ' '),
                          ),
                        if (item.status != null)
                          _miniBadge(
                            context,
                            item.status!.replaceAll('_', ' '),
                            icon: item.status == 'FINISHED'
                                ? LucideIcons.circle_check
                                : null,
                          ),
                        if (item.streamingServices.isNotEmpty)
                          StreamingServiceBadges(
                            services: item.streamingServices,
                          ),
                        if (item.averageScore != null)
                          _miniBadge(
                            context,
                            '${(item.averageScore! / 10).toStringAsFixed(1)} / 10',
                          ),
                      ],
                    ),
                ],
              ),
            ),
            if (!colors.minimal)
              Icon(
                LucideIcons.chevron_right,
                color: colors.textMuted,
                size: 17,
              ),
          ],
        ),
      ),
    );
  }

  Widget _miniBadge(BuildContext context, String text, {IconData? icon}) {
    final colors = context.thadamColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: colors.surfaceRaised,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11, color: colors.textMuted),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              text,
              style: AppTypography.monoLabel(
                color: colors.textMuted,
                fontSize: 10,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
