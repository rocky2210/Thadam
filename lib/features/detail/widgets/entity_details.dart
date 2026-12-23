import 'package:thadam/core/widgets/thadam_snack_bar.dart';
import 'package:thadam/core/widgets/design/thadam_spinner.dart';
import 'package:flutter/material.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/core/widgets/design/thadam_media_image.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:thadam/core/di/service_locator.dart';
import 'package:thadam/core/network/anilist_client.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/features/home/models/home_models.dart';

/// A scrollable biography or studio profile backed by AniList.
class EntityDetails extends StatefulWidget {
  final int id;
  final String kind;
  final bool fullPage;
  final void Function(BuildContext, MediaItem) onOpenWork;

  const EntityDetails._({
    required this.id,
    required this.kind,
    required this.fullPage,
    required this.onOpenWork,
  });

  static Future<void> open(
    BuildContext context,
    int id,
    String kind, {
    required void Function(BuildContext, MediaItem) onOpenWork,
    bool fullPage = false,
  }) {
    final details = EntityDetails._(
      id: id,
      kind: kind,
      fullPage: fullPage,
      onOpenWork: onOpenWork,
    );
    if (fullPage) {
      return Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => details));
    }
    return showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: context.thadamAnimationStyle,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => details,
    );
  }

  @override
  State<EntityDetails> createState() => _EntityDetailsState();
}

class _EntityDetailsState extends State<EntityDetails> {
  Map<String, dynamic>? _data;
  bool _failed = false;
  bool _savingFavorite = false;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _failed = false;
      _data = null;
    });
    const works = '''
      (perPage: 12, sort: POPULARITY_DESC) {
        nodes {
          id title { romaji english native } coverImage { large }
          bannerImage type format status episodes chapters averageScore isAdult
        }
      }
    ''';
    final fields = switch (widget.kind) {
      'Studio' => 'name isAnimationStudio siteUrl favourites',
      'Staff' =>
        'isFavourite name { full native } image { large } '
            'description(asHtml: false) gender age siteUrl favourites '
            'primaryOccupations yearsActive',
      _ =>
        'isFavourite name { full native } image { large } '
            'description(asHtml: false) gender age siteUrl favourites',
    };
    final connection = widget.kind == 'Staff' ? 'media: staffMedia' : 'media';
    try {
      final response = await getIt<AnilistClient>().query(
        'query Entity(\$id: Int) { ${widget.kind}(id: \$id) { $fields $connection$works } }',
        variables: {'id': widget.id},
      );
      if (mounted) {
        setState(() {
          _data = response[widget.kind] as Map<String, dynamic>?;
          _failed = _data == null;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    final content = _failed
        ? Center(
            child: TextButton.icon(
              onPressed: _load,
              icon: const Icon(LucideIcons.refresh_cw),
              label: const Text('Retry details'),
            ),
          )
        : _data == null
        ? const Center(child: ThadamSpinner())
        : ListenableBuilder(
            listenable: SettingsManager(),
            builder: (_, _) => _content(colors),
          );
    if (widget.fullPage) {
      return Scaffold(
        backgroundColor: colors.background,
        appBar: AppBar(title: Text(widget.kind)),
        body: SafeArea(top: false, child: content),
      );
    }
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * .82,
      child: content,
    );
  }

  Widget _content(ThadamColors colors) {
    final data = _data!;
    final name = data['name'] is String
        ? data['name'] as String
        : data['name']?['full'] as String? ?? '';
    final image = data['image']?['large'] as String?;
    // Keep hidden spoiler text hidden in previews.
    final description = (data['description'] as String? ?? '')
        .replaceAll(RegExp(r'~![\s\S]*?!~'), '[Spoiler hidden]')
        .replaceAll(RegExp(r'<[^>]*>'), '');
    final works = (data['media']?['nodes'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .where((work) => work['id'] is int && (work['id'] as int) > 0)
        .map(MediaItem.fromJson)
        .where((work) => SettingsManager().allowsMedia(work.isAdult))
        .toList(growable: false);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      children: [
        if (!widget.fullPage)
          Align(
            alignment: Alignment.centerRight,
            child: IconButton(
              tooltip: 'Close',
              onPressed: () => Navigator.pop(context),
              icon: const Icon(LucideIcons.x),
            ),
          ),
        if (image != null)
          Center(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: CachedNetworkImage(
                imageUrl: image,
                width: 112,
                height: 144,
                fit: BoxFit.cover,
                errorWidget: (_, __, ___) => const Icon(LucideIcons.user),
              ),
            ),
          ),
        const SizedBox(height: 12),
        Text(name, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        if (data['name'] is Map && data['name']['native'] != null)
          Text(data['name']['native'] as String),
        Wrap(
          spacing: 16,
          runSpacing: 8,
          children: [
            if (data['gender'] != null) Text('${data['gender']}'),
            if (data['age'] != null) Text('Age ${data['age']}'),
            if (data['favourites'] != null)
              Text('${data['favourites']} favorites'),
            if (data['isAnimationStudio'] == true)
              const Text('Animation studio'),
          ],
        ),
        if (data['primaryOccupations'] is List)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text((data['primaryOccupations'] as List).join(', ')),
          ),
        if (widget.kind != 'Studio')
          TextButton.icon(
            onPressed: _savingFavorite ? null : _toggleFavorite,
            icon: Icon(
              data['isFavourite'] == true
                  ? LucideIcons.heart
                  : LucideIcons.heart_plus,
              size: 18,
            ),
            label: Text(
              data['isFavourite'] == true
                  ? 'Remove favorite'
                  : 'Add to favorites',
            ),
          ),
        const SizedBox(height: 16),
        if (description.isNotEmpty)
          SelectableText(
            description,
            style: TextStyle(color: colors.textMuted, height: 1.5),
          ),
        if (works.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text('Known for', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final work in works) _workCard(colors, work),
        ],
        if (data['siteUrl'] != null)
          TextButton.icon(
            onPressed: () => _open(data['siteUrl'] as String),
            icon: const Icon(LucideIcons.external_link, size: 16),
            label: const Text('View on AniList'),
          ),
      ],
    );
  }

  Widget _workCard(ThadamColors colors, MediaItem work) {
    final type = switch (work.type) {
      'ANIME' => 'Anime',
      'MANGA' => 'Manga',
      _ => null,
    };
    final placeholder = ColoredBox(
      color: colors.surfaceRaised,
      child: Icon(LucideIcons.image_off, color: colors.textMuted, size: 17),
    );
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: colors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        leading: SizedBox(
          width: 38,
          height: 52,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: work.coverImage.isEmpty
                ? placeholder
                : ThadamMediaImage(
                    isAdult: work.isAdult,
                    imageUrl: work.coverImage,
                    fit: BoxFit.cover,
                    memCacheWidth: (38 * MediaQuery.devicePixelRatioOf(context))
                        .ceil(),
                    errorWidget: (_, _, _) => placeholder,
                  ),
          ),
        ),
        title: Text(work.title, maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: type == null ? null : Text(type),
        trailing: const Icon(LucideIcons.chevron_right, size: 17),
        onTap: () => widget.onOpenWork(context, work),
      ),
    );
  }

  Future<void> _toggleFavorite() async {
    if (_savingFavorite) return;
    setState(() => _savingFavorite = true);
    final argument = widget.kind == 'Staff' ? 'staffId' : 'characterId';
    final connection = widget.kind == 'Staff' ? 'staff' : 'characters';
    try {
      await getIt<AnilistClient>().query(
        'mutation Favorite(\$id: Int) { ToggleFavourite($argument: \$id) { $connection { nodes { id } } } }',
        variables: {'id': widget.id},
      );
      if (mounted) {
        setState(() => _data!['isFavourite'] = _data!['isFavourite'] != true);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          ThadamSnackBar(
            content: Text(
              'Could not update favorite. Check your AniList connection.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _savingFavorite = false);
    }
  }

  void _open(String? url) {
    if (url != null) {
      launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    }
  }
}
