import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/widgets/thadam_snack_bar.dart';
import 'package:thadam/core/widgets/design/thadam_spinner.dart';
import 'package:thadam/features/detail/screens/media_detail_screen.dart';
import 'package:thadam/features/home/models/home_models.dart';
import 'package:thadam/features/profile/screens/public_profile_screen.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/core/widgets/design/thadam_media_image.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'activity_liked_members_screen.dart';
import 'activity_service.dart';

class ActivityInteractions extends ChangeNotifier {
  ActivityInteractions(this.service, this.viewerId);

  final ActivityService service;
  final int? viewerId;
  final _likes = <(int, bool), ActivityLike>{};
  final _pending = <(int, bool)>{};
  final _replies = <int, int>{};
  bool _disposed = false;

  bool get canInteract =>
      !_disposed && viewerId != null && viewerId == service.viewerId;

  ActivityLike likeOf(int id, bool reply, ActivityLike initial) =>
      _likes[(id, reply)] ?? initial;

  bool likePending(int id, bool reply) => _pending.contains((id, reply));

  int repliesFor(ActivityPost post) => _replies[post.id] ?? post.replyCount;

  void recordReply(ActivityPost post) {
    if (!canInteract) return;
    _replies[post.id] = repliesFor(post) + 1;
    notifyListeners();
  }

  Future<void> toggleLike(int id, bool reply) async {
    final key = (id, reply);
    if (!canInteract || !_pending.add(key)) return;
    notifyListeners();
    try {
      final updated = await service.toggleLike(id, reply: reply);
      if (canInteract) _likes[key] = updated;
    } finally {
      _pending.remove(key);
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class ActivityCard extends StatelessWidget {
  const ActivityCard({
    super.key,
    required this.post,
    required this.interactions,
    this.openReplies,
  });

  final ActivityPost post;
  final ActivityInteractions interactions;
  final VoidCallback? openReplies;

  Color? _statusColor(BuildContext context, String status) {
    final isDark = context.thadamColors.isDark;
    return switch (status.trim().toLowerCase()) {
      'read chapter' ||
      'watching' ||
      'watched episode' ||
      'reread chapter' ||
      'rewatched' ||
      'rewatched episode' ||
      'rereading' ||
      'rewatching' =>
        isDark ? const Color(0xFF90CDA4) : const Color(0xFF32704B),
      'plans to read' || 'plans to watch' =>
        isDark ? const Color(0xFF8BBEFF) : const Color(0xFF235FA7),
      'completed' => isDark ? const Color(0xFFACADB0) : const Color(0xFF6B6C70),
      'dropped' => isDark ? const Color(0xFFF49396) : const Color(0xFFAB373D),
      'paused reading' ||
      'paused watching' ||
      'on hold' => isDark ? const Color(0xFFE9CA70) : const Color(0xFF765C13),
      _ => null,
    };
  }

  Widget _buildStatus(BuildContext context, String status) {
    final label = Text(
      [status, if (post.progress case final progress?) progress].join(' '),
    );
    final color = _statusColor(context, status);
    if (color == null) return label;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Color.lerp(context.thadamColors.surface, color, 0.24),
        border: BorderDirectional(start: BorderSide(color: color, width: 3)),
      ),
      child: label,
    );
  }

  @override
  Widget build(BuildContext context) {
    final media = post.media;
    final body = post.text?.trim();
    return _ActivitySurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ActivityByline(
            author: post.author,
            createdAt: post.createdAt,
            recipient: post.recipient,
            isPrivate: post.isPrivate,
          ),
          if (body != null && body.isNotEmpty) ...[
            const SizedBox(height: 12),
            _ActivityText(text: body),
          ],
          if (post.status case final status?) ...[
            const SizedBox(height: 12),
            _buildStatus(context, status),
          ],
          if (media != null) ...[
            const SizedBox(height: 8),
            _ActivityMediaTile(media: media),
          ],
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            children: [
              _ActivityLikeButton(
                id: post.id,
                initial: post.like,
                interactions: interactions,
              ),
              if (openReplies != null)
                ListenableBuilder(
                  listenable: interactions,
                  builder: (context, _) {
                    final count = interactions.repliesFor(post);
                    return TextButton.icon(
                      onPressed: openReplies,
                      icon: const Icon(LucideIcons.message_square, size: 17),
                      label: Text(count == 1 ? '1 reply' : '$count replies'),
                    );
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class ActivityReplyCard extends StatelessWidget {
  const ActivityReplyCard({
    super.key,
    required this.reply,
    required this.interactions,
  });

  final ActivityReply reply;
  final ActivityInteractions interactions;

  @override
  Widget build(BuildContext context) => _ActivitySurface(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _ActivityByline(author: reply.author, createdAt: reply.createdAt),
        if (reply.text.isNotEmpty) ...[
          const SizedBox(height: 10),
          _ActivityText(text: reply.text),
        ],
        _ActivityLikeButton(
          id: reply.id,
          initial: reply.like,
          reply: true,
          interactions: interactions,
        ),
      ],
    ),
  );
}

class _ActivityLikeButton extends StatelessWidget {
  const _ActivityLikeButton({
    required this.id,
    required this.initial,
    required this.interactions,
    this.reply = false,
  });

  final int id;
  final ActivityLike initial;
  final bool reply;
  final ActivityInteractions interactions;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: interactions,
    builder: (context, _) {
      final like = interactions.likeOf(id, reply, initial);
      final pending = interactions.likePending(id, reply);
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            style: IconButton.styleFrom(
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              minimumSize: const Size(40, 48),
              padding: const EdgeInsets.symmetric(horizontal: 6),
              foregroundColor: like.liked ? context.thadamColors.error : null,
            ),
            tooltip: !interactions.canInteract
                ? 'Connect AniList to like'
                : like.liked
                ? 'Unlike'
                : 'Like',
            onPressed: !interactions.canInteract || pending
                ? null
                : () async {
                    try {
                      await interactions.toggleLike(id, reply);
                    } catch (_) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          ThadamSnackBar(
                            content: const Text('Could not update the like.'),
                          ),
                        );
                      }
                    }
                  },
            icon: pending
                ? const ThadamSpinner(size: 16)
                : Icon(
                    like.liked ? Icons.favorite : LucideIcons.heart,
                    size: 17,
                  ),
          ),
          TextButton(
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 48),
              padding: const EdgeInsetsDirectional.only(end: 8),
            ),
            onPressed: like.count <= 0
                ? null
                : () {
                    final screen = ActivityLikedMembersScreen(
                      service: interactions.service,
                      id: id,
                      reply: reply,
                    );
                    Navigator.of(
                      context,
                    ).push(MaterialPageRoute<void>(builder: (_) => screen));
                  },
            child: Text(like.count == 1 ? '1 like' : '${like.count} likes'),
          ),
        ],
      );
    },
  );
}

class _ActivityByline extends StatelessWidget {
  const _ActivityByline({
    required this.author,
    required this.createdAt,
    this.recipient,
    this.isPrivate = false,
  });

  final ActivityAuthor author;
  final DateTime createdAt;
  final ActivityAuthor? recipient;
  final bool isPrivate;

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    final theme = Theme.of(context).textTheme;
    final date = MaterialLocalizations.of(context);
    final avatar = author.avatar;
    final target = recipient;
    final byline = Row(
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
              Text(author.name, style: theme.titleSmall),
              if (target != null)
                InkWell(
                  onTap: target.id == null
                      ? null
                      : () => PublicProfileScreen.open(
                          context,
                          target.id!,
                          name: target.name,
                          avatar: target.avatar,
                        ),
                  child: Text('To ${target.name}', style: theme.bodySmall),
                ),
              Text(
                '${date.formatShortDate(createdAt)} · '
                '${date.formatTimeOfDay(TimeOfDay.fromDateTime(createdAt))}',
                style: theme.bodySmall?.copyWith(color: colors.textMuted),
              ),
            ],
          ),
        ),
        if (isPrivate)
          const Tooltip(
            message: 'Private message',
            child: Icon(LucideIcons.lock, size: 16),
          ),
      ],
    );
    final id = author.id;
    return id == null
        ? byline
        : InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => PublicProfileScreen.open(
              context,
              id,
              name: author.name,
              avatar: avatar,
            ),
            child: byline,
          );
  }
}

class _ActivityMediaTile extends StatelessWidget {
  const _ActivityMediaTile({required this.media});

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
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                MediaDetailScreen(mediaId: media.id, initialItem: media),
          ),
        ),
      ),
    );
  }
}

class _ActivityText extends StatelessWidget {
  const _ActivityText({required this.text});

  final String text;

  Uri? _webUri(String? value) {
    final uri = value == null ? null : Uri.tryParse(value);
    return uri != null &&
            uri.host.isNotEmpty &&
            (uri.scheme == 'https' || uri.scheme == 'http')
        ? uri
        : null;
  }

  void _open(Uri? uri) {
    if (uri != null) launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) => MarkdownBody(
    data: text.replaceAll(RegExp(r'~![\s\S]*?!~'), '[Spoiler hidden]'),
    onTapLink: (_, href, _) => _open(_webUri(href)),
    imageBuilder: (uri, _, alt) {
      final image = _webUri(uri.toString());
      if (image == null) return const SizedBox.shrink();
      return TextButton.icon(
        onPressed: () => _open(image),
        icon: const Icon(LucideIcons.image, size: 16),
        label: Text(alt == null || alt.isEmpty ? 'Open image' : alt),
      );
    },
  );
}

class _ActivitySurface extends StatelessWidget {
  const _ActivitySurface({required this.child});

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
