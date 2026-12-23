import 'package:flutter/material.dart';
import 'package:thadam/core/widgets/design/thadam_media_image.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/theme/app_typography.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/core/settings/settings_enums.dart';
import 'package:thadam/features/list/models/media_list_models.dart';

class MediaListCard extends StatelessWidget {
  final MediaListEntry entry;
  // Some catalogs track fractional chapters. Keep the integer model intact.
  final ({num progress, num? total})? chapterCounts;
  num get _progress => chapterCounts?.progress ?? entry.progress;
  num? get _chapters => chapterCounts?.total ?? entry.chapters;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onIncrement;
  final VoidCallback? onStatusSelect;
  final AppListStyle style;
  final EdgeInsetsGeometry? padding;
  final bool showAiredProgress;
  final bool movie;
  final String? progressLabel;
  final Object? coverHeroTag;
  final Listenable? airingClock;

  const MediaListCard({
    super.key,
    required this.entry,
    this.chapterCounts,
    this.onTap,
    this.onLongPress,
    this.onIncrement,
    this.onStatusSelect,
    this.style = AppListStyle.compactGrid,
    this.padding,
    this.showAiredProgress = false,
    this.movie = false,
    this.progressLabel,
    this.coverHeroTag,
    this.airingClock,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    if (colors.minimal && !style.isGrid) return _plainRow(colors);
    switch (style) {
      case AppListStyle.coverOnlyGrid:
        return _buildCoverOnlyGrid(context);
      case AppListStyle.compactGrid:
        return _buildCompactGrid(context);
      case AppListStyle.comfortable:
        return _buildComfortableRow(context);
      case AppListStyle.compact:
        return _buildCompactRow(context);
      case AppListStyle.minimalList:
        return _buildMinimalRow(context);
    }
  }

  // ─── Cover Only Grid ────────────────────────────────────────────────────────

  Widget _buildCoverOnlyGrid(BuildContext context) {
    final colors = context.thadamColors;
    final settings = SettingsManager();

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Card(
        color: colors.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        margin: EdgeInsets.zero,
        child: Stack(
          fit: StackFit.expand,
          children: [
            _buildCoverImage(colors, borderRadius: BorderRadius.zero),
            _buildGridTopBadges(context, settings),
          ],
        ),
      ),
    );
  }

  // ─── Compact Grid ──────────────────────────────────────────────────────────

  Widget _buildCompactGrid(BuildContext context) {
    final colors = context.thadamColors;
    final settings = SettingsManager();

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 0.65,
            child: Card(
              color: colors.surface,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              margin: EdgeInsets.zero,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _buildCoverImage(colors, borderRadius: BorderRadius.zero),
                  _buildGridTopBadges(context, settings),
                ],
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
              child: Text(
                entry.title,
                style: AppTypography.sans(
                  color: colors.text,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
                maxLines: settings.compactGridTitleRows.clamp(1, 3),
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─── Grid Top Badges ──────────────────

  Widget _buildGridTopBadges(BuildContext context, SettingsManager settings) {
    final colors = context.thadamColors;

    final isAnime = entry.type == 'ANIME';
    final total = isAnime ? entry.episodes : _chapters;
    final prefix = movie
        ? ''
        : isAnime
        ? 'Ep. '
        : 'Ch. ';
    final progress = _progress;
    final airing = entry.nextAiringEpisode;
    final remaining = (total != null && total > progress)
        ? total - progress
        : 0;

    final showProgress = settings.showProgressInList;
    final showRemaining = settings.showRemainingProgress && remaining > 0;

    if (colors.minimal) {
      return _withAiringClock(() {
        final labels = _minimalLabels(settings, total, grid: true);
        if (labels.isEmpty) return const SizedBox.shrink();
        return Align(
          alignment: Alignment.bottomLeft,
          child: Container(
            margin: const EdgeInsets.all(4),
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xD9101010),
              borderRadius: BorderRadius.circular(5),
            ),
            child: Text(
              labels.join(' · '),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.sans(color: Colors.white, fontSize: 11),
            ),
          ),
        );
      });
    }

    return Stack(
      children: [
        // Remaining badge top-left
        if (entry.status == 'COMPLETED')
          Positioned(
            top: 6,
            left: 6,
            child: Tooltip(
              message: 'Completed',
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  color: Color(0xD9121214),
                  shape: BoxShape.circle,
                ),
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(
                    LucideIcons.circle_check,
                    color: Colors.white,
                    size: 13,
                  ),
                ),
              ),
            ),
          )
        else if (showRemaining)
          Positioned(
            top: 6,
            left: 6,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xD9121214),
                borderRadius: BorderRadius.circular(20),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x40000000),
                    blurRadius: 4,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Text(
                '$remaining left',
                style: AppTypography.sans(
                  color: colors.warning,
                  fontWeight: FontWeight.bold,
                  fontSize: 10,
                ),
              ),
            ),
          ),

        // Progress badge top-right
        if (showProgress)
          Positioned(
            top: 6,
            right: 6,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xD9121214),
                borderRadius: BorderRadius.circular(20),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x40000000),
                    blurRadius: 4,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Text(
                progressLabel ??
                    '$prefix$progress${total != null && total > 0 ? '/$total' : ''}',
                style: AppTypography.sans(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 10,
                ),
              ),
            ),
          ),

        // Score badge bottom-left
        if (settings.showScoreInList && entry.score > 0)
          Positioned(
            bottom: 6,
            left: 6,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xD9121214),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(LucideIcons.star, size: 12, color: colors.star),
                  const SizedBox(width: 2),
                  Text(
                    _formatScore(entry.score, settings.scoreFormat),
                    style: AppTypography.sans(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),

        // Airing countdown badge bottom-right
        if (settings.showAiringInList && airing != null)
          Positioned(
            bottom: 6,
            right: 6,
            child: _withAiringClock(() {
              final countdown = _countdown(airing);
              if (countdown.isEmpty) return const SizedBox.shrink();
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: colors.accent.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  countdown,
                  style: AppTypography.sans(
                    color: colors.onAccent,
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              );
            }),
          ),
      ],
    );
  }

  Widget _buildComfortableRow(BuildContext context) =>
      _buildReferenceRow(context, comfortable: true);

  static const _compactActionWidth = 48.0;

  Widget _buildCompactRow(BuildContext context) =>
      _buildReferenceRow(context, comfortable: false);

  Widget _buildReferenceRow(BuildContext context, {required bool comfortable}) {
    final colors = context.thadamColors;
    final settings = SettingsManager();
    final anime = entry.type == 'ANIME';
    final total = anime ? entry.episodes : _chapters;
    final knownTotal = total != null && total > 0;
    final border = colors.isDark ? const Color(0xFF3D4446) : colors.border;
    final coverWidth = comfortable ? 88.0 : 66.0;
    final actionWidth = comfortable ? 60.0 : _compactActionWidth;
    final count = knownTotal ? '$_progress / $total' : '$_progress';
    final showAction = settings.showQuickProgress;

    Widget timer(String countdown) => Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
        decoration: BoxDecoration(
          color: colors.accent.withValues(alpha: .10),
          borderRadius: BorderRadius.circular(5),
        ),
        child: _airingSubtitle(colors, countdown),
      ),
    );
    Widget metric(String label, String value, {bool primary = false}) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.sans(color: colors.textMuted, fontSize: 11),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: AppTypography.sans(
            color: primary ? colors.text : colors.textMuted,
            fontSize: 14,
          ),
        ),
      ],
    );

    return Container(
      margin:
          padding ?? const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: colors.isDark ? const Color(0xFF0D0F10) : colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
      ),
      child: Stack(
        children: [
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: coverWidth,
            child: GestureDetector(
              onTap: onTap,
              onLongPress: onLongPress,
              child: _buildCoverImage(colors, borderRadius: BorderRadius.zero),
            ),
          ),
          Padding(
            padding: EdgeInsets.only(
              left: coverWidth,
              right: showAction ? actionWidth : 0,
            ),
            child: GestureDetector(
              onTap: onTap,
              onLongPress: onLongPress,
              behavior: HitTestBehavior.opaque,
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: comfortable ? 132 : 102),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(11, 10, 11, 9),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.sans(
                          color: colors.text,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      _withAiringClock(() {
                        final countdown = anime && settings.showAiringInList
                            ? _subtitleText()
                            : '';
                        final showTimer = countdown.isNotEmpty;
                        final aired = _airedEpisodes;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              height: comfortable && !showTimer ? 28 : 7,
                            ),
                            if (comfortable) ...[
                              if (showTimer) ...[
                                timer(countdown),
                                const SizedBox(height: 6),
                              ],
                              if (settings.showProgressInList)
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: metric(
                                        anime ? 'Watched' : 'Read',
                                        progressLabel ?? '$_progress',
                                        primary: true,
                                      ),
                                    ),
                                    if (anime && aired != null) ...[
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: metric('Aired', '$aired'),
                                      ),
                                    ],
                                    if (anime && knownTotal) ...[
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: metric('Total', '$total'),
                                      ),
                                    ],
                                  ],
                                ),
                            ] else ...[
                              if (settings.showProgressInList)
                                Text(
                                  progressLabel ?? count,
                                  style: AppTypography.sans(
                                    color: colors.textMuted,
                                    fontSize: 12,
                                  ),
                                ),
                              if (showTimer) ...[
                                const SizedBox(height: 6),
                                timer(countdown),
                              ],
                            ],
                            if (settings.showProgressInList) ...[
                              SizedBox(
                                height: showTimer || comfortable ? 8 : 18,
                              ),
                              _progressBar(colors, total, _progress),
                            ],
                          ],
                        );
                      }),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (showAction)
            Positioned(
              right: 0,
              top: 0,
              bottom: 0,
              width: actionWidth,
              child: _referenceAction(
                colors,
                border,
                comfortable: comfortable,
                anime: anime,
                total: total,
              ),
            ),
        ],
      ),
    );
  }

  List<String> _minimalLabels(
    SettingsManager settings,
    num? total, {
    bool grid = false,
  }) {
    final known = total != null && total > 0;
    final count = known ? '$_progress / $total' : '$_progress';
    final unit = movie
        ? 'movie'
        : entry.type == 'ANIME'
        ? 'episodes'
        : 'chapters';
    final countdown = settings.showAiringInList ? _subtitleText() : '';
    return [
      if (!movie &&
          settings.showRemainingProgress &&
          total != null &&
          total > _progress)
        '${total - _progress} left'
      else if (settings.showProgressInList)
        progressLabel ?? (grid ? count : '$count $unit'),
      if (settings.showScoreInList && entry.score > 0)
        '★ ${_formatScore(entry.score, settings.scoreFormat)}',
      if (countdown.isNotEmpty) countdown,
    ];
  }

  Widget _plainRow(ThadamColors colors) {
    final anime = entry.type == 'ANIME';
    final total = anime ? entry.episodes : _chapters;
    final settings = SettingsManager();
    final (width, height) = switch (style) {
      AppListStyle.comfortable => (72.0, 98.0),
      AppListStyle.minimalList => (40.0, 50.0),
      _ => (56.0, 68.0),
    };
    return Container(
      margin: padding ?? const EdgeInsets.symmetric(horizontal: 16),
      padding: EdgeInsets.symmetric(
        vertical: style == AppListStyle.minimalList ? 6 : 10,
      ),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.border, width: .5)),
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              onLongPress: onLongPress,
              child: Row(
                children: [
                  _buildCoverImage(colors, width: width, height: height),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.sans(
                            color: colors.text,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        _withAiringClock(() {
                          final labels = _minimalLabels(settings, total);
                          if (labels.isEmpty) return const SizedBox.shrink();
                          return Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              labels.join(' · '),
                              style: AppTypography.sans(
                                color: colors.textMuted,
                                fontSize: 13,
                              ),
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (settings.showQuickProgress)
            _referenceAction(
              colors,
              colors.border,
              comfortable: false,
              anime: anime,
              total: total,
            ),
        ],
      ),
    );
  }

  Widget _referenceAction(
    ThadamColors colors,
    Color border, {
    required bool comfortable,
    required bool anime,
    required num? total,
  }) {
    final completed = entry.status == 'COMPLETED';
    final planning = movie || entry.status == 'PLANNING';
    final atEnd = total != null && total > 0 && _progress >= total;
    final callback = completed
        ? null
        : planning
        ? onStatusSelect
        : atEnd
        ? null
        : onIncrement;
    final color = colors.forStatus(entry.status);
    final label = completed
        ? 'Completed'
        : planning
        ? 'Status'
        : comfortable
        ? (anime ? 'Next EP' : 'Next CH')
        : 'Next';
    if (colors.minimal) {
      return GestureDetector(
        onLongPress: onLongPress,
        child: IconButton(
          tooltip: label,
          onPressed: callback,
          color: colors.accent,
          icon: Icon(
            completed
                ? LucideIcons.circle_check
                : planning
                ? LucideIcons.clock
                : LucideIcons.plus,
          ),
        ),
      );
    }
    return Container(
      decoration: BoxDecoration(
        color: color.withValues(alpha: .04),
        border: Border(left: BorderSide(color: border)),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: callback,
          onLongPress: onLongPress,
          child: Semantics(
            button: callback != null,
            label: label,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (completed)
                  Icon(
                    LucideIcons.circle_check,
                    size: 20,
                    color: colors.success,
                  )
                else ...[
                  Icon(
                    planning ? LucideIcons.clock : LucideIcons.plus,
                    size: planning ? 20 : 26,
                    color: callback == null ? colors.textMuted : color,
                  ),
                  const SizedBox(height: 6),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        style: AppTypography.sans(
                          color: color,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMinimalRow(BuildContext context) =>
      _buildListRow(context, coverWidth: 44, coverHeight: 68);

  Widget _buildListRow(
    BuildContext context, {
    required double coverWidth,
    required double coverHeight,
    bool showScore = false,
  }) {
    final colors = context.thadamColors;
    final settings = SettingsManager();
    final total = entry.type == 'ANIME' ? entry.episodes : _chapters;
    final count = total != null && total > 0
        ? '$_progress / $total'
        : '$_progress';
    final border = colors.isDark ? const Color(0xFF3D4446) : colors.border;
    final showAction = settings.showQuickProgress;
    return Container(
      margin:
          padding ?? const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: colors.isDark ? const Color(0xFF101214) : colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Stack(
        children: [
          Padding(
            padding: EdgeInsets.only(
              right: showAction ? _compactActionWidth : 0,
            ),
            child: GestureDetector(
              onTap: onTap,
              onLongPress: onLongPress,
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Row(
                  children: [
                    _buildCoverImage(
                      colors,
                      width: coverWidth,
                      height: coverHeight,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: coverHeight),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              entry.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.sans(
                                color: colors.text,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 9),
                            Row(
                              children: [
                                Expanded(
                                  child: settings.showAiringInList
                                      ? _withAiringClock(() {
                                          final countdown = _subtitleText();
                                          return countdown.isEmpty
                                              ? const SizedBox.shrink()
                                              : _airingSubtitle(
                                                  colors,
                                                  countdown,
                                                );
                                        })
                                      : const SizedBox.shrink(),
                                ),
                                if (settings.showProgressInList) ...[
                                  const SizedBox(width: 6),
                                  Flexible(
                                    fit: FlexFit.tight,
                                    child: Text(
                                      progressLabel ?? count,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.right,
                                      style: AppTypography.sans(
                                        color: colors.forStatus(entry.status),
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            if (showScore &&
                                settings.showScoreInList &&
                                entry.score > 0) ...[
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Icon(
                                    LucideIcons.star,
                                    size: 12,
                                    color: colors.star,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    _formatScore(
                                      entry.score,
                                      settings.scoreFormat,
                                    ),
                                    style: AppTypography.sans(
                                      color: colors.textMuted,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            if (settings.showProgressInList) ...[
                              const SizedBox(height: 10),
                              _withAiringClock(
                                () => _progressBar(colors, total, _progress),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (showAction)
            Positioned(
              right: 0,
              top: 0,
              bottom: 0,
              width: _compactActionWidth,
              child: _referenceAction(
                colors,
                border,
                comfortable: false,
                anime: entry.type == 'ANIME',
                total: total,
              ),
            ),
        ],
      ),
    );
  }

  // ─── Helpers ───────────────────────────────────────────────────────────────

  Widget _buildCoverImage(
    ThadamColors colors, {
    double? width,
    double? height,
    BorderRadiusGeometry borderRadius = const BorderRadius.all(
      Radius.circular(8),
    ),
  }) {
    final isAsset = entry.coverImage.startsWith('assets/');
    final placeholder = ColoredBox(color: colors.surfaceRaised);
    final unavailable = ColoredBox(
      color: colors.surfaceRaised,
      child: Icon(LucideIcons.image_off, color: colors.textMuted),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final logicalWidth = width ?? constraints.maxWidth;
        final cacheWidth = logicalWidth.isFinite && logicalWidth > 0
            ? (logicalWidth * MediaQuery.devicePixelRatioOf(context)).ceil()
            : null;

        Widget unfilteredImage({double? width, double? height}) {
          if (isAsset) {
            return Image.asset(
              entry.coverImage,
              width: width,
              height: height,
              fit: BoxFit.cover,
              cacheWidth: cacheWidth,
              errorBuilder: (_, _, _) => unavailable,
            );
          }

          return CachedNetworkImage(
            imageUrl: entry.coverImage,
            width: width,
            height: height,
            fit: BoxFit.cover,
            memCacheWidth: cacheWidth,
            fadeInDuration: Duration.zero,
            fadeOutDuration: Duration.zero,
            placeholder: (_, _) => placeholder,
            errorWidget: (_, _, _) => unavailable,
          );
        }

        Widget image({double? width, double? height}) => ThadamMediaCover(
          isAdult: entry.isAdult,
          child: unfilteredImage(width: width, height: height),
        );

        final cover = ClipRRect(
          borderRadius: borderRadius,
          child: image(width: width, height: height ?? double.infinity),
        );
        final tag = coverHeroTag;
        if (tag == null) return cover;
        return Hero(
          tag: tag,
          // Match the card's decoded image throughout the flight. The overlay
          // provides the animated bounds, so it can build without a size lookup.
          flightShuttleBuilder: (_, _, _, _, _) => ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox.expand(child: image()),
          ),
          child: cover,
        );
      },
    );
  }

  String _subtitleText() {
    final airing = entry.nextAiringEpisode;
    if (airing != null &&
        !airing.hasAired &&
        entry.status.toUpperCase() != 'COMPLETED') {
      return _countdown(airing);
    }
    return '';
  }

  String _countdown(NextAiringEpisode airing) {
    if (airingClock != null && (airing.airingAt ?? 0) <= 0) return '';
    return airing.humanReadable;
  }

  Widget _withAiringClock(Widget Function() buildContent) {
    final clock = airingClock;
    final airing = entry.nextAiringEpisode;
    if (clock == null ||
        airing == null ||
        airing.airingAt == null ||
        airing.hasAired) {
      return buildContent();
    }
    return ListenableBuilder(
      listenable: clock,
      builder: (_, _) => buildContent(),
    );
  }

  int? get _airedEpisodes {
    if (entry.type != 'ANIME') return null;
    final total = entry.episodes;
    final knownTotal = total != null && total > 0;
    final next = entry.nextAiringEpisode;
    if (next != null && next.episode > 0) {
      return (next.hasAired ? next.episode : next.episode - 1)
          .clamp(0, knownTotal ? total : next.episode)
          .toInt();
    }
    return entry.mediaStatus == 'FINISHED' && knownTotal ? total : null;
  }

  Widget _progressBar(ThadamColors colors, num? total, num progress) {
    final statusColor = colors.forStatus(entry.status);
    final knownTotal = total != null && total > 0;
    final value = knownTotal
        ? (progress / total).clamp(0.0, 1.0)
        : (progress > 0 ? 1.0 : 0.0);
    final aired = showAiredProgress && knownTotal ? _airedEpisodes : null;
    final hasUnwatchedAired = aired != null && aired > progress;
    final trackColor = statusColor.withValues(alpha: knownTotal ? 0.18 : 0.10);
    final indicator = LinearProgressIndicator(
      value: value,
      backgroundColor: hasUnwatchedAired ? Colors.transparent : trackColor,
      valueColor: AlwaysStoppedAnimation<Color>(
        statusColor.withValues(alpha: knownTotal ? 1.0 : 0.42),
      ),
      minHeight: 4,
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: hasUnwatchedAired && total != null
          ? ColoredBox(
              color: trackColor,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: FractionallySizedBox(
                      alignment: AlignmentDirectional.centerStart,
                      widthFactor: aired / total,
                      child: ColoredBox(
                        color: colors.success.withValues(alpha: 0.42),
                      ),
                    ),
                  ),
                  indicator,
                ],
              ),
            )
          : indicator,
    );
  }

  Widget _airingSubtitle(ThadamColors colors, String countdown) => Row(
    children: [
      Icon(LucideIcons.clock, size: 13, color: colors.accent),
      const SizedBox(width: 4),
      Expanded(
        child: Text(
          countdown,
          style: AppTypography.sans(
            color: colors.accent,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    ],
  );

  String _formatScore(double score, ScoreFormat format) {
    switch (format) {
      case ScoreFormat.point100:
        return (score * 10).toStringAsFixed(0);
      case ScoreFormat.point10Decimal:
        return score.toStringAsFixed(1);
      case ScoreFormat.point10:
        return score.toStringAsFixed(0);
      case ScoreFormat.point5:
        return (score / 2).toStringAsFixed(1);
      case ScoreFormat.point3:
        if (score >= 7) return ':)';
        if (score >= 4) return ':|';
        return ':(';
      case ScoreFormat.heart:
        return score >= 6 ? '<3' : '';
      case ScoreFormat.smiley:
        return score >= 6 ? '^_^' : '-_-';
    }
  }
}
