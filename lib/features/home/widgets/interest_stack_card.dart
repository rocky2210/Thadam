import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/features/home/services/interest_stacks_service.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

class InterestStackCard extends StatelessWidget {
  const InterestStackCard({
    super.key,
    required this.stack,
    required this.onTap,
    this.compact = false,
    this.preview,
  });

  final InterestStack stack;
  final VoidCallback onTap;
  final bool compact;
  final Widget? preview;

  @override
  Widget build(BuildContext context) => StackSummaryCard(
    title: stack.title,
    subtitle: compact || stack.author.isEmpty
        ? stack.countLabel
        : '@${stack.author} · ${stack.countLabel}',
    description: stack.description,
    compact: compact,
    onTap: onTap,
    preview: preview ?? StackCovers(anime: stack.anime, entries: stack.entries),
  );
}

class StackSummaryCard extends StatelessWidget {
  const StackSummaryCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.preview,
    required this.onTap,
    this.description = '',
    this.compact = false,
  });
  final String title, subtitle, description;
  final Widget preview;
  final VoidCallback onTap;
  final bool compact;
  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    final theme = Theme.of(context).textTheme;
    return Card(
      color: colors.minimal ? Colors.transparent : colors.surface,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: colors.minimal
            ? BorderSide.none
            : BorderSide(color: colors.border),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              preview,
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: compact ? theme.titleSmall : theme.titleMedium,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: compact ? 1 : 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.bodySmall?.copyWith(color: colors.textMuted),
                    ),
                    if (!compact && description.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.bodySmall?.copyWith(
                          color: colors.textMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (!compact)
                Icon(
                  LucideIcons.chevron_right,
                  color: colors.textMuted,
                  size: 18,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class StackPreview extends StatefulWidget {
  const StackPreview({
    super.key,
    required this.service,
    required this.stack,
    required this.showAdultContent,
  });

  final InterestStacksService service;
  final InterestStack stack;
  final bool showAdultContent;

  @override
  State<StackPreview> createState() => _StackPreviewState();
}

class _StackPreviewState extends State<StackPreview> {
  late final _details = widget.service.detail(
    widget.stack.id,
    showAdultContent: widget.showAdultContent,
  );

  @override
  Widget build(BuildContext context) => FutureBuilder<InterestStack>(
    future: _details,
    builder: (context, snapshot) => StackCovers(
      anime: widget.stack.anime,
      entries: snapshot.data?.entries ?? const [],
    ),
  );
}

class StackCovers extends StatelessWidget {
  const StackCovers({
    super.key,
    required this.anime,
    required this.entries,
    this.large = false,
  });

  final bool anime;
  final List<InterestStackEntry> entries;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final covers = entries
        .map((entry) => entry.cover)
        .whereType<String>()
        .where((cover) => cover.isNotEmpty)
        .take(large ? 3 : 2)
        .toList();
    return StackCoverGroup(anime: anime, large: large, covers: covers);
  }
}

class StackCoverGroup extends StatelessWidget {
  const StackCoverGroup({
    super.key,
    required this.anime,
    required this.covers,
    this.large = false,
  });
  final bool anime, large;
  final List<String> covers;
  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    final coverWidth = large ? 76.0 : 29.0;
    final step = coverWidth * 0.53;
    final width = coverWidth + step * (large ? 2 : 1);
    return SizedBox(
      width: width,
      height: coverWidth * 1.48,
      child: covers.isEmpty
          ? DecoratedBox(
              decoration: BoxDecoration(
                color: colors.surfaceRaised,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                anime ? LucideIcons.tv : LucideIcons.book_open,
                size: 18,
                color: colors.accent,
              ),
            )
          : Stack(
              children: [
                for (var index = 0; index < covers.length; index++)
                  PositionedDirectional(
                    start:
                        (width - coverWidth - step * (covers.length - 1)) / 2 +
                        step * index,
                    top: index * (large ? 4.0 : 2.0),
                    bottom: 4 - index * 2.0,
                    width: coverWidth,
                    child: StackCover(url: covers[index]),
                  ),
              ],
            ),
    );
  }
}

class StackCover extends StatelessWidget {
  const StackCover({super.key, this.url});

  final String? url;

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    final fallback = ColoredBox(
      color: colors.surfaceRaised,
      child: Center(
        child: Icon(LucideIcons.image, color: colors.textMuted, size: 16),
      ),
    );
    final imageUrl = url;
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: imageUrl == null || imageUrl.isEmpty
          ? fallback
          : CachedNetworkImage(
              imageUrl: imageUrl,
              fit: BoxFit.cover,
              placeholder: (_, _) => fallback,
              errorWidget: (_, _, _) => fallback,
            ),
    );
  }
}
