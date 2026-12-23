import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/theme/app_typography.dart';
import 'package:thadam/core/constants/app_constants.dart';
import 'package:thadam/core/widgets/design/thadam_media_image.dart';
import 'package:thadam/features/detail/models/anime_episode.dart';

mixin EpisodeLayout<T extends StatefulWidget> on State<T> {
  String _episodeFilter = 'All';
  String _episodeSearch = '';
  bool _episodeSortAscending = true;

  String? get episodePoster;
  bool? get adultEpisodes;
  String? get episodeSource;
  List<Widget> episodeSlivers(
    ThadamColors colors,
    List<AnimeEpisode> episodes,
    int watched, {
    Set<int>? watchedNumbers,
  }) {
    var filtered = episodes;

    // Filter by watch status
    filtered = filtered.where((ep) {
      return switch (_episodeFilter) {
        'Watched' =>
          watchedNumbers?.contains(ep.number) ??
              (ep.number > 0 && ep.number <= watched),
        'Unwatched' =>
          !(watchedNumbers?.contains(ep.number) ?? (ep.number <= watched)),
        _ => true,
      };
    }).toList();

    // Filter by search
    if (_episodeSearch.trim().isNotEmpty) {
      final q = _episodeSearch.toLowerCase();
      filtered = filtered
          .where(
            (ep) =>
                ep.title.toLowerCase().contains(q) ||
                ep.number.toString().contains(q) ||
                (ep.japaneseTitle?.toLowerCase().contains(q) ?? false),
          )
          .toList();
    }

    // Sort
    if (_episodeSortAscending) {
      filtered.sort((a, b) => a.number.compareTo(b.number));
    } else {
      filtered.sort((a, b) => b.number.compareTo(a.number));
    }

    return [
      // Controls: filter chips + search + sort
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  // Filter chips
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: ['All', 'Watched', 'Unwatched'].map((filter) {
                          final selected = _episodeFilter == filter;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(filter),
                              selected: selected,
                              onSelected: (_) =>
                                  setState(() => _episodeFilter = filter),
                              selectedColor: colors.accent.withValues(
                                alpha: .18,
                              ),
                              backgroundColor: colors.surfaceRaised,
                              side: BorderSide(
                                color: selected ? colors.accent : colors.border,
                              ),
                              labelStyle: AppTypography.sans(
                                color: selected
                                    ? colors.accent
                                    : colors.textMuted,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                  // Sort toggle
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      _episodeSortAscending
                          ? LucideIcons.arrow_up
                          : LucideIcons.arrow_down,
                      size: 18,
                      color: colors.textMuted,
                    ),
                    tooltip: _episodeSortAscending
                        ? 'Oldest first'
                        : 'Newest first',
                    onPressed: () => setState(
                      () => _episodeSortAscending = !_episodeSortAscending,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              // Search
              Container(
                height: 38,
                decoration: BoxDecoration(
                  color: colors.surfaceRaised,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: colors.border.withValues(alpha: .5),
                    width: .5,
                  ),
                ),
                child: TextField(
                  onChanged: (v) => setState(() => _episodeSearch = v.trim()),
                  style: AppTypography.sans(color: colors.text, fontSize: 13),
                  decoration: InputDecoration(
                    hintText: 'Search episodes...',
                    hintStyle: AppTypography.sans(
                      color: colors.textMuted,
                      fontSize: 13,
                    ),
                    prefixIcon: Icon(
                      LucideIcons.search,
                      color: colors.textMuted,
                      size: 16,
                    ),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),

      SliverList.builder(
        itemCount: filtered.length,
        itemBuilder: (context, index) {
          final ep = filtered[index];
          final isWatched =
              watchedNumbers?.contains(ep.number) ??
              (ep.number > 0 && ep.number <= watched);
          return GestureDetector(
            onTap: () => _showEpisodeDetails(ep),
            child: Stack(
              children: [
                Container(
                  margin: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 5,
                  ),
                  padding: const EdgeInsets.all(14),
                  decoration: colors.minimal
                      ? null
                      : BoxDecoration(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(
                            AppConstants.cardRadius,
                          ),
                          border: Border.all(
                            color: isWatched
                                ? colors.success.withValues(alpha: .6)
                                : colors.border,
                          ),
                        ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(9),
                        child: SizedBox(
                          width: 82,
                          height: 52,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              _episodeImage(ep, colors),
                              Positioned(
                                left: 4,
                                bottom: 4,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: .72),
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                  child: Text(
                                    '${ep.number}',
                                    style: AppTypography.monoLabel(
                                      color: Colors.white,
                                      fontSize: 9,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              ep.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.sans(
                                color: colors.text,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (ep.japaneseTitle != null &&
                                ep.japaneseTitle != ep.title)
                              Text(
                                ep.japaneseTitle!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.sans(
                                  color: colors.textMuted,
                                  fontSize: 11,
                                ),
                              ),
                            if (ep.description != null &&
                                ep.description!.trim().isNotEmpty)
                              Text(
                                ep.description!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.sans(
                                  color: colors.textMuted,
                                  fontSize: 11,
                                ),
                              ),
                            if (ep.site != null && ep.site!.isNotEmpty)
                              Text(
                                ep.site!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.monoLabel(
                                  color: colors.accent,
                                  fontSize: 9,
                                ),
                              ),
                            if (ep.aired != null ||
                                ep.duration != null ||
                                (ep.score != null && ep.score!.isNotEmpty))
                              Padding(
                                padding: const EdgeInsets.only(top: 3),
                                child: Row(
                                  children: [
                                    if (ep.aired != null)
                                      Flexible(
                                        child: Text(
                                          ep.aired!,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTypography.monoLabel(
                                            color: colors.textMuted,
                                            fontSize: 9,
                                          ),
                                        ),
                                      ),
                                    if (ep.aired != null &&
                                        (ep.duration != null ||
                                            (ep.score != null &&
                                                ep.score!.isNotEmpty)))
                                      Text(
                                        '  |  ',
                                        style: AppTypography.monoLabel(
                                          color: colors.textMuted,
                                          fontSize: 9,
                                        ),
                                      ),
                                    if (ep.duration != null)
                                      Text(
                                        '${ep.duration}m',
                                        style: AppTypography.monoLabel(
                                          color: colors.textMuted,
                                          fontSize: 9,
                                        ),
                                      ),
                                    if (ep.duration != null &&
                                        ep.score != null &&
                                        ep.score!.isNotEmpty)
                                      Text(
                                        '  |  ',
                                        style: AppTypography.monoLabel(
                                          color: colors.textMuted,
                                          fontSize: 9,
                                        ),
                                      ),
                                    if (ep.score != null &&
                                        ep.score!.isNotEmpty)
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            LucideIcons.star,
                                            size: 10,
                                            color: colors.warning,
                                          ),
                                          const SizedBox(width: 2),
                                          Text(
                                            ep.score!,
                                            style: AppTypography.monoLabel(
                                              color: colors.warning,
                                              fontSize: 9,
                                            ),
                                          ),
                                        ],
                                      ),
                                  ],
                                ),
                              ),
                            if (ep.isFiller)
                              Text(
                                'Filler',
                                style: AppTypography.monoLabel(
                                  color: colors.warning,
                                  fontSize: 9,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (isWatched)
                  Positioned(
                    top: 5,
                    right: 16,
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: colors.success,
                        borderRadius: const BorderRadius.only(
                          bottomLeft: Radius.circular(8),
                        ),
                      ),
                      child: Icon(
                        LucideIcons.check,
                        size: 14,
                        color: colors.onAccent,
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),

      if (episodeSource != null)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            child: Center(
              child: Text(
                'Episode data: $episodeSource',
                style: AppTypography.monoLabel(
                  color: colors.textMuted,
                  fontSize: 10,
                ),
              ),
            ),
          ),
        ),
    ];
  }

  Widget _episodeImage(
    AnimeEpisode episode,
    ThadamColors colors, {
    BoxFit posterFit = BoxFit.cover,
  }) {
    final thumbnail = episode.thumbnail?.trim() ?? '';
    final poster = episodePoster?.trim() ?? '';
    final placeholder = ColoredBox(
      color: colors.surfaceRaised,
      child: Center(
        child: Icon(LucideIcons.film, size: 18, color: colors.textMuted),
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final cacheWidth =
            (constraints.maxWidth * MediaQuery.devicePixelRatioOf(context))
                .ceil();
        Widget image(String url, BoxFit fit, Widget fallback) =>
            ThadamMediaImage(
              isAdult: adultEpisodes,
              imageUrl: url,
              fit: fit,
              memCacheWidth: cacheWidth,
              fadeInDuration: Duration.zero,
              fadeOutDuration: Duration.zero,
              errorWidget: (_, _, _) => fallback,
            );
        final fallback = poster.isEmpty || poster == thumbnail
            ? placeholder
            : image(poster, posterFit, placeholder);
        return thumbnail.isEmpty
            ? fallback
            : image(thumbnail, BoxFit.cover, fallback);
      },
    );
  }

  void _showEpisodeDetails(AnimeEpisode episode) {
    showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: context.thadamAnimationStyle,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheetContext).height * .8,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (episode.thumbnail?.trim().isNotEmpty == true ||
                  episodePoster?.trim().isNotEmpty == true)
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: SizedBox(
                    width: double.infinity,
                    height: 180,
                    child: _episodeImage(
                      episode,
                      sheetContext.thadamColors,
                      posterFit: BoxFit.contain,
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              Text(
                'Episode ${episode.number} · ${episode.title}',
                style: Theme.of(sheetContext).textTheme.titleLarge,
              ),
              if (episode.japaneseTitle?.isNotEmpty == true)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(episode.japaneseTitle!),
                ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 6,
                children: [
                  if (episode.aired != null)
                    Chip(label: Text('Aired ${episode.aired}')),
                  if (episode.duration != null)
                    Chip(label: Text('${episode.duration} min')),
                  if (episode.score != null)
                    Chip(label: Text('Rating ${episode.score}')),
                  if (episode.isFiller) const Chip(label: Text('Filler')),
                ],
              ),
              const SizedBox(height: 12),
              SelectableText(
                episode.description?.isNotEmpty == true
                    ? episode.description!.replaceAll(RegExp(r'<[^>]*>'), '')
                    : 'No episode synopsis available.',
                style: const TextStyle(height: 1.5),
              ),
              if (episodeSource != null)
                Padding(
                  padding: const EdgeInsets.only(top: 20),
                  child: Text(
                    'Episode data: $episodeSource',
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

Widget detailInfoCards(
  ThadamColors colors,
  String title,
  List<(String, String)> fields,
) {
  return Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: AppTypography.display(color: colors.text, fontSize: 18),
        ),
        const SizedBox(height: 12),
        if (colors.minimal) ...[
          Divider(color: colors.border, height: 1, thickness: .5),
          for (final (label, value) in fields)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: AppTypography.sans(
                        color: colors.textMuted,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      value,
                      textAlign: TextAlign.end,
                      style: AppTypography.sans(
                        color: colors.text,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ] else
          LayoutBuilder(
            builder: (context, constraints) {
              final singleColumn =
                  fields.length == 1 ||
                  constraints.maxWidth < 265 ||
                  MediaQuery.textScalerOf(context).scale(14) > 21;
              final width = singleColumn
                  ? constraints.maxWidth
                  : (constraints.maxWidth - 8) / 2;
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (label, value) in fields)
                    Container(
                      width: width,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            label,
                            style: AppTypography.sans(
                              color: colors.textMuted,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            value,
                            style: AppTypography.sans(
                              color: colors.text,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
      ],
    ),
  );
}

SliverToBoxAdapter detailViewModeHeader(
  ThadamColors colors,
  String title,
  bool isGrid,
  ValueChanged<bool> onChanged,
) {
  return SliverToBoxAdapter(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 12, 4),
      child: Row(
        children: [
          Text(
            title,
            style: AppTypography.display(color: colors.text, fontSize: 18),
          ),
          const Spacer(),
          IconButton(
            tooltip: 'List view',
            onPressed: () => onChanged(false),
            icon: Icon(
              LucideIcons.list,
              size: 19,
              color: !isGrid ? colors.accent : colors.textMuted,
            ),
          ),
          IconButton(
            tooltip: 'Card view',
            onPressed: () => onChanged(true),
            icon: Icon(
              LucideIcons.grid_2x2,
              size: 18,
              color: isGrid ? colors.accent : colors.textMuted,
            ),
          ),
        ],
      ),
    ),
  );
}

Widget detailPersonCard(
  ThadamColors colors, {
  required String name,
  required String image,
  required bool grid,
  required String subtitle,
  required VoidCallback onTap,
}) {
  return GestureDetector(
    onTap: onTap,
    onLongPress: onTap,
    child: Container(
      margin: grid
          ? EdgeInsets.zero
          : const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      padding: const EdgeInsets.all(8),
      decoration: colors.minimal
          ? null
          : BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: colors.border, width: .5),
            ),
      child: grid
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: image.isNotEmpty
                        ? CachedNetworkImage(
                            imageUrl: image,
                            width: double.infinity,
                            fit: BoxFit.cover,
                          )
                        : Container(color: colors.surfaceRaised),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.sans(
                    color: colors.text,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.sans(
                    color: colors.textMuted,
                    fontSize: 10,
                  ),
                ),
              ],
            )
          : Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: image.isNotEmpty
                      ? CachedNetworkImage(
                          imageUrl: image,
                          width: 48,
                          height: 56,
                          fit: BoxFit.cover,
                        )
                      : Container(
                          width: 48,
                          height: 56,
                          color: colors.surfaceRaised,
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.sans(
                          color: colors.text,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: AppTypography.sans(
                          color: colors.textMuted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  LucideIcons.chevron_right,
                  color: colors.textMuted,
                  size: 18,
                ),
              ],
            ),
    ),
  );
}

Widget detailRelationCard(
  ThadamColors colors, {
  required String relTitle,
  required String relType,
  required String relCover,
  required bool? isAdult,
  required String format,
  required bool grid,
  required VoidCallback onTap,
  String? formatLabel,
}) {
  return GestureDetector(
    onTap: onTap,
    child: Container(
      margin: grid
          ? EdgeInsets.zero
          : const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      padding: const EdgeInsets.all(9),
      decoration: colors.minimal
          ? null
          : BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: colors.border, width: .5),
            ),
      child: grid
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (relCover.isNotEmpty)
                          ThadamMediaImage(
                            isAdult: isAdult,
                            imageUrl: relCover,
                            fit: BoxFit.cover,
                          )
                        else
                          ColoredBox(color: colors.surfaceRaised),
                        if (format.isNotEmpty)
                          Positioned(
                            bottom: 6,
                            left: 6,
                            right: 6,
                            child: Align(
                              alignment: Alignment.bottomLeft,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: .72),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 3,
                                  ),
                                  child: Text(
                                    formatLabel ?? format,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.sans(
                                      color: Colors.white,
                                      fontSize: 10,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  relTitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.sans(
                    color: colors.text,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  relType.replaceAll('_', ' '),
                  style: AppTypography.monoLabel(
                    color: colors.accent,
                    fontSize: 9,
                  ),
                ),
              ],
            )
          : Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: relCover.isNotEmpty
                      ? ThadamMediaImage(
                          isAdult: isAdult,
                          imageUrl: relCover,
                          width: 44,
                          height: 60,
                          fit: BoxFit.cover,
                        )
                      : Container(
                          width: 44,
                          height: 60,
                          color: colors.surfaceRaised,
                        ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        relType.replaceAll('_', ' '),
                        style: AppTypography.monoLabel(
                          color: colors.accent,
                          fontSize: 9,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        relTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.sans(
                          color: colors.text,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        format,
                        style: AppTypography.sans(
                          color: colors.textMuted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(LucideIcons.chevron_right, color: colors.textMuted),
              ],
            ),
    ),
  );
}
