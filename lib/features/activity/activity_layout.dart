import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/features/home/models/home_models.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/core/widgets/design/thadam_media_image.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

class ActivitySurface extends StatelessWidget {
  const ActivitySurface({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    return Card(
      margin: EdgeInsets.zero,
      color: colors.surface,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: colors.border),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(padding: const EdgeInsets.all(12), child: child),
    );
  }
}

class ActivityHeader extends StatelessWidget {
  const ActivityHeader({
    super.key,
    required this.name,
    this.avatar,
    required this.createdAt,
    this.recipient,
    this.isPrivate = false,
    this.privateLabel = 'Private',
  });
  final String name, privateLabel;
  final String? avatar;
  final DateTime? createdAt;
  final Widget? recipient;
  final bool isPrivate;
  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    final theme = Theme.of(context).textTheme;
    final date = MaterialLocalizations.of(context);
    final avatar = this.avatar;
    return Row(
      children: [
        CircleAvatar(
          radius: 17,
          backgroundColor: colors.surfaceRaised,
          backgroundImage: avatar == null || avatar.isEmpty
              ? null
              : CachedNetworkImageProvider(avatar, maxWidth: 96),
          onBackgroundImageError: avatar == null || avatar.isEmpty
              ? null
              : (_, _) {},
          child: avatar == null || avatar.isEmpty
              ? const Icon(LucideIcons.user, size: 16)
              : null,
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: theme.titleSmall),
              ?recipient,
              if (createdAt case final createdAt?)
                Text(
                  '${date.formatShortDate(createdAt)} · '
                  '${date.formatTimeOfDay(TimeOfDay.fromDateTime(createdAt))}',
                  style: theme.bodySmall?.copyWith(color: colors.textMuted),
                ),
            ],
          ),
        ),
        if (isPrivate)
          Tooltip(
            message: privateLabel,
            child: const Icon(LucideIcons.lock, size: 16),
          ),
      ],
    );
  }
}

class ActivityStatusBand extends StatelessWidget {
  const ActivityStatusBand({
    super.key,
    required this.color,
    required this.child,
  });
  final Color color;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: colors.selectedControlFill(color),
        borderRadius: BorderRadius.circular(10),
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: colors.selectedControlInk(color)),
        child: child,
      ),
    );
  }
}

class ActivityMediaTile extends StatelessWidget {
  const ActivityMediaTile({
    super.key,
    required this.media,
    required this.onTap,
  });
  final VoidCallback onTap;

  final MediaItem media;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: SettingsManager(),
      builder: (context, _) => SettingsManager().allowsMedia(media.isAdult)
          ? _buildTile(context)
          : const SizedBox.shrink(),
    );
  }

  Widget _buildTile(BuildContext context) {
    final colors = context.thadamColors;
    return Material(
      color: colors.surfaceRaised,
      borderRadius: BorderRadius.circular(8),
      child: ListTile(
        dense: true,
        leading: media.coverImage.isEmpty
            ? null
            : ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: ThadamMediaImage(
                  isAdult: media.isAdult,
                  imageUrl: media.coverImage,
                  width: 30,
                  height: 42,
                  memCacheWidth: 96,
                  fit: BoxFit.cover,
                  errorWidget: (_, _, _) => const SizedBox(width: 30),
                ),
              ),
        title: Text(media.title, maxLines: 2, overflow: TextOverflow.ellipsis),
        trailing: const Icon(LucideIcons.chevron_right, size: 16),
        onTap: onTap,
      ),
    );
  }
}
