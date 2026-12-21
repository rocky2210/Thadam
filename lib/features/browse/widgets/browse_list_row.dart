import 'package:flutter/material.dart';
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

  const BrowseListRow({super.key, required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    return ThadamTappable(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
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
                width: 58,
                height: 82,
                memCacheWidth: (58 * MediaQuery.devicePixelRatioOf(context))
                    .ceil(),
                fadeInDuration: Duration.zero,
                fadeOutDuration: Duration.zero,
                fit: BoxFit.cover,
                errorWidget: (_, _, _) => Container(
                  width: 58,
                  height: 82,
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
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (item.format != null)
                        _miniBadge(context, item.format!.replaceAll('_', ' ')),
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
            Icon(LucideIcons.chevron_right, color: colors.textMuted, size: 17),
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
