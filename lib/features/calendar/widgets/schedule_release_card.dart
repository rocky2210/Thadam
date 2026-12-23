import 'package:thadam/core/widgets/design/thadam_media_image.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/theme/app_typography.dart';
import 'package:thadam/features/calendar/models/schedule_models.dart';
import 'package:thadam/features/streaming/widgets/streaming_service_badges.dart';
import 'package:flutter/material.dart';
import 'package:thadam/core/widgets/design/thadam_spinner.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

class MinimalCalendarDay extends StatelessWidget {
  const MinimalCalendarDay({
    super.key,
    required this.date,
    required this.selected,
    required this.count,
    required this.onTap,
  });

  final DateTime date;
  final bool selected;
  final int? count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    final today = DateUtils.isSameDay(date, DateTime.now());
    final local = MaterialLocalizations.of(context);
    final diameter = MediaQuery.textScalerOf(context).scale(14) + 19;
    return Semantics(
      button: true,
      selected: selected,
      label: [
        local.formatMediumDate(date),
        if (today) 'Today',
        if (count != null) '$count shows',
      ].join(', '),
      child: InkWell(
        onTap: onTap,
        child: ExcludeSemantics(
          child: SizedBox(
            width: diameter + 6,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  local.narrowWeekdays[date.weekday % 7],
                  style: AppTypography.sans(
                    color: colors.textMuted,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 3),
                Container(
                  width: diameter,
                  height: diameter,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? colors.accent : null,
                    border: today ? Border.all(color: colors.accent) : null,
                  ),
                  child: Text(
                    '${date.day}',
                    style: AppTypography.sans(
                      color: selected ? colors.onAccent : colors.text,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                ),
                Text(
                  count == null ? '' : '$count',
                  style: AppTypography.sans(color: colors.accent, fontSize: 10),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ScheduleReleaseCard extends StatelessWidget {
  const ScheduleReleaseCard({
    super.key,
    required this.item,
    required this.now,
    required this.onTap,
    this.progress,
    this.onMarkWatched,
    this.saving = false,
    this.compact = false,
    this.timeUnknown = false,
  });

  final AiringScheduleItem item;
  final DateTime now;
  final VoidCallback onTap;
  final int? progress;
  final VoidCallback? onMarkWatched;
  final bool saving;
  final bool compact;
  final bool timeUnknown;

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    final aired = !item.airDateTime.isAfter(now);
    final watched = item.episode > 0 && (progress ?? -1) >= item.episode;
    final time = MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(item.airDateTime),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    final score = item.media.averageScore;
    final format = item.media.format?.replaceAll('_', ' ');
    final remaining = item.episode - (progress ?? 0) - (aired ? 0 : 1);

    if (colors.minimal) {
      return ListTile(
        contentPadding: EdgeInsets.zero,
        onTap: onTap,
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox.square(
            dimension: 48,
            child: _poster(context, colors),
          ),
        ),
        title: Text(
          item.media.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.sans(
            color: aired ? colors.textMuted : colors.text,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          [
            if (item.episode > 0) 'Ep ${item.episode}',
            if (watched) 'Watched' else if (aired && !timeUnknown) 'Aired',
            if (item.episode <= 0 && format != null) format,
          ].join(' · '),
          style: AppTypography.sans(color: colors.textMuted, fontSize: 13),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (onMarkWatched != null || saving)
              IconButton(
                tooltip: 'Mark watched',
                onPressed: saving ? null : onMarkWatched,
                icon: saving
                    ? const ThadamSpinner(size: 16)
                    : Icon(LucideIcons.check, size: 18, color: colors.accent),
              ),
            Text(
              timeUnknown ? 'TBA' : time,
              style: AppTypography.sans(
                color: aired ? colors.textMuted : colors.text,
                fontSize: 13,
              ),
            ),
          ],
        ),
      );
    }
    return Material(
      color: colors.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: colors.border),
        borderRadius: BorderRadius.circular(14),
      ),
      child: InkWell(
        onTap: onTap,
        child: Stack(
          children: [
            Positioned(
              top: 0,
              bottom: 0,
              left: 0,
              width: 78,
              child: _poster(context, colors),
            ),
            Container(
              width: double.infinity,
              constraints: const BoxConstraints(minHeight: 118),
              margin: const EdgeInsets.only(left: 78),
              padding: const EdgeInsets.fromLTRB(11, 10, 9, 10),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    item.media.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.sans(
                      color: colors.text,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Wrap(
                    spacing: 5,
                    runSpacing: 5,
                    children: [
                      _badge(
                        colors,
                        timeUnknown ? 'Time TBA' : time,
                        icon: LucideIcons.clock,
                      ),
                      if (!timeUnknown)
                        _badge(
                          colors,
                          item.relativeTime(now),
                          tint: aired ? null : colors.accent,
                        ),
                      if (!compact && score != null && score > 0)
                        _badge(
                          colors,
                          (score / 10).toStringAsFixed(1),
                          icon: LucideIcons.star,
                          tint: colors.star,
                        ),
                    ],
                  ),
                  if (!compact &&
                      (format != null || item.genres.isNotEmpty)) ...[
                    const SizedBox(height: 7),
                    Wrap(
                      spacing: 5,
                      runSpacing: 5,
                      children: [
                        for (final genre in item.genres.take(2))
                          _badge(colors, genre),
                        if (format != null) _badge(colors, format),
                      ],
                    ),
                  ],
                  if (progress != null &&
                      (progress! > 0 || onMarkWatched != null || saving)) ...[
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            watched
                                ? 'Watched'
                                : remaining > 1
                                ? 'On episode $progress · $remaining behind'
                                : 'On episode $progress',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.sans(
                              color: watched
                                  ? colors.success
                                  : colors.textMuted,
                              fontSize: 11,
                            ),
                          ),
                        ),
                        if (watched)
                          Icon(
                            LucideIcons.circle_check,
                            size: 16,
                            color: colors.success,
                          )
                        else if (saving)
                          const ThadamSpinner(size: 16, strokeWidth: 2)
                        else if (onMarkWatched != null)
                          IconButton(
                            tooltip: 'Mark episode ${item.episode} watched',
                            visualDensity: VisualDensity.compact,
                            onPressed: onMarkWatched,
                            color: colors.accent,
                            icon: const Icon(LucideIcons.check, size: 18),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _poster(BuildContext context, ThadamColors colors) {
    final url = item.media.coverImage;
    final placeholder = ColoredBox(
      color: colors.surfaceRaised,
      child: Center(
        child: Icon(LucideIcons.image_off, color: colors.textMuted, size: 18),
      ),
    );
    final cover = url.isEmpty
        ? placeholder
        : ThadamMediaImage(
            isAdult: item.media.isAdult,
            imageUrl: url,
            fit: BoxFit.cover,
            memCacheWidth: (78 * MediaQuery.devicePixelRatioOf(context)).ceil(),
            fadeInDuration: Duration.zero,
            fadeOutDuration: Duration.zero,
            placeholder: (_, _) => placeholder,
            errorWidget: (_, _, _) => placeholder,
          );

    return Stack(
      fit: StackFit.expand,
      children: [
        cover,
        if (!colors.minimal && item.episode > 0)
          Positioned(
            left: 5,
            bottom: 5,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0xC0000000),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(5, 3, 5, 3),
                child: Text(
                  'EP ${item.episode}',
                  style: AppTypography.sans(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        if (item.media.streamingServices.isNotEmpty)
          Positioned(
            top: 5,
            right: 5,
            child: StreamingServiceBadges(
              services: item.media.streamingServices,
            ),
          ),
      ],
    );
  }

  Widget _badge(
    ThadamColors colors,
    String label, {
    IconData? icon,
    Color? tint,
  }) {
    final foreground = tint ?? colors.textMuted;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tint?.withValues(alpha: .12) ?? colors.surfaceRaised,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 11, color: foreground),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(
                label,
                style: AppTypography.sans(color: foreground, fontSize: 11),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
