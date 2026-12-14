import 'package:thadam/core/di/service_locator.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/widgets/design/thadam_spinner.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:url_launcher/url_launcher.dart';

import 'editorial_entry.dart';
import 'editorial_service.dart';

class EditorialDetailScreen extends StatefulWidget {
  const EditorialDetailScreen({
    super.key,
    required this.feed,
    required this.entry,
  });

  final EditorialFeed feed;
  final EditorialEntry entry;

  @override
  State<EditorialDetailScreen> createState() => _EditorialDetailScreenState();
}

class _EditorialDetailScreenState extends State<EditorialDetailScreen> {
  late Future<({EditorialDetail detail, bool hasInlineCover})> _detail;

  @override
  void initState() {
    super.initState();
    _detail = _fetch();
  }

  Future<({EditorialDetail detail, bool hasInlineCover})> _fetch() async {
    final detail = await getIt<EditorialService>().fetchDetail(
      widget.feed,
      widget.entry.id,
    );
    final cover = detail.entry.image ?? widget.entry.image;
    final markdown = detail.markdown;
    final source = detail.entry.source ?? widget.entry.source;
    return (
      detail: detail,
      hasInlineCover:
          cover != null &&
          markdown != null &&
          _containsCover(markdown, cover, source),
    );
  }

  bool _containsCover(String markdown, Uri cover, Uri? source) {
    bool matches(md.Node node) {
      if (node is! md.Element) return false;
      if (node.tag == 'img') {
        final uri = editorialWebUri(node.attributes['src'], base: source);
        // MyAnimeList often adds a query to the cover URL only in feed metadata.
        return uri == cover ||
            (uri != null &&
                uri.host == 'cdn.myanimelist.net' &&
                uri.host == cover.host &&
                uri.path == cover.path);
      }
      return node.children?.any(matches) ?? false;
    }

    return md.Document(
      extensionSet: md.ExtensionSet.gitHubFlavored,
    ).parse(markdown).any(matches);
  }

  Future<void> _openLink(Uri uri) async {
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      // Fall through to the same feedback as a false result.
    }
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Could not open the link.')));
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    final theme = Theme.of(context);
    final text = theme.textTheme;
    return FutureBuilder<({EditorialDetail detail, bool hasInlineCover})>(
      future: _detail,
      builder: (context, snapshot) {
        final detail = snapshot.data?.detail;
        final entry = detail?.entry ?? widget.entry;
        final source = entry.source ?? widget.entry.source;
        final image = entry.image ?? widget.entry.image;
        final metadata = editorialMetadata(context, entry);
        final excerpt = entry.excerpt ?? widget.entry.excerpt;
        final markdown = detail?.markdown;
        final loading = snapshot.connectionState != ConnectionState.done;
        final showCover = !loading && snapshot.data?.hasInlineCover != true;

        return Scaffold(
          appBar: AppBar(
            title: Text(widget.feed.label),
            actions: [
              if (source != null)
                IconButton(
                  icon: const Icon(LucideIcons.external_link),
                  onPressed: () => _openLink(source),
                  tooltip: 'Open original',
                ),
            ],
          ),
          body: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        entry.title,
                        style: text.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (metadata.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          metadata,
                          style: text.bodySmall?.copyWith(
                            color: colors.textMuted,
                          ),
                        ),
                      ],
                      if (showCover && image != null) ...[
                        const SizedBox(height: 16),
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: _EditorialImage(uri: image, maxHeight: 280),
                        ),
                      ],
                      const SizedBox(height: 16),
                      if (markdown != null)
                        MarkdownBody(
                          data: markdown,
                          selectable: true,
                          styleSheet: MarkdownStyleSheet.fromTheme(theme)
                              .copyWith(
                                blockSpacing: 14,
                                p: text.bodyMedium?.copyWith(height: 1.6),
                                a: text.bodyMedium?.copyWith(
                                  color: colors.accent,
                                  decoration: TextDecoration.underline,
                                  decorationColor: colors.accent,
                                ),
                              ),
                          onTapLink: (_, href, _) {
                            final uri = editorialWebUri(href, base: source);
                            if (uri != null) _openLink(uri);
                          },
                          imageBuilder: (url, title, alt) {
                            final uri = editorialWebUri(
                              url.toString(),
                              base: source,
                            );
                            if (uri == null) return const SizedBox.shrink();
                            return _EditorialImage(
                              uri: uri,
                              description: alt ?? title,
                            );
                          },
                        )
                      else if (excerpt != null)
                        Text(
                          excerpt,
                          style: text.bodyMedium?.copyWith(height: 1.6),
                        ),
                      if (loading) ...[
                        const SizedBox(height: 16),
                        const Center(child: ThadamSpinner()),
                      ] else if (snapshot.hasError) ...[
                        const SizedBox(height: 16),
                        const Text('Could not load the full story.'),
                        TextButton(
                          onPressed: () => setState(() => _detail = _fetch()),
                          child: const Text('Try again'),
                        ),
                      ] else if (markdown == null && source != null) ...[
                        const SizedBox(height: 12),
                        TextButton.icon(
                          onPressed: () => _openLink(source),
                          icon: const Icon(LucideIcons.external_link, size: 16),
                          label: const Text('Read the original'),
                        ),
                      ] else if (markdown == null && excerpt == null)
                        const Text('The full story is unavailable.'),
                      if (detail != null && detail.tags.isNotEmpty) ...[
                        const SizedBox(height: 20),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final tag in detail.tags)
                              Chip(
                                label: Text(tag),
                                visualDensity: VisualDensity.compact,
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _EditorialImage extends StatelessWidget {
  const _EditorialImage({
    required this.uri,
    this.description,
    this.maxHeight = 420,
  });

  final Uri uri;
  final String? description;
  final double maxHeight;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: description,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: CachedNetworkImage(
            imageUrl: uri.toString(),
            fit: BoxFit.contain,
            errorWidget: (_, _, _) => const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }
}

String editorialMetadata(BuildContext context, EditorialEntry entry) {
  final author = entry.author;
  final date = entry.publishedAt;
  return [
    if (author != null) author,
    if (date != null) MaterialLocalizations.of(context).formatMediumDate(date),
  ].join(' · ');
}
