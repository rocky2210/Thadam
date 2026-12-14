import 'package:thadam/core/di/service_locator.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/widgets/design/thadam_spinner.dart';
import 'package:thadam/features/detail/services/manga_updates_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:url_launcher/url_launcher.dart';

class MangaPublicationSliver extends StatefulWidget {
  const MangaPublicationSliver({
    super.key,
    required this.media,
    required this.active,
  });

  final Map<String, dynamic> media;
  final bool active;

  @override
  State<MangaPublicationSliver> createState() => _MangaPublicationSliverState();
}

class _MangaPublicationSliverState extends State<MangaPublicationSliver> {
  final _service = getIt<MangaUpdatesService>();
  final _releases = <MangaRelease>[];
  final _releaseIds = <int>{};
  MangaPublication? _publication;
  var _started = false;
  var _loading = false;
  var _failed = false;
  var _loadingReleases = false;
  var _releaseFailed = false;
  var _hasMore = true;
  var _page = 0;

  @override
  void initState() {
    super.initState();
    if (widget.active) _loadPublication();
  }

  @override
  void didUpdateWidget(covariant MangaPublicationSliver oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_started) _loadPublication();
  }

  Future<void> _loadPublication() async {
    setState(() {
      _started = true;
      _loading = true;
      _failed = false;
    });
    try {
      final publication = await _service.fetchPublication(widget.media);
      if (!mounted) return;
      setState(() {
        _publication = publication;
        _loading = false;
      });
      if (publication != null) await _loadReleases(publication.id);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _failed = true;
        _loading = false;
      });
    }
  }

  Future<void> _loadReleases(int id) async {
    if (_loadingReleases || !_hasMore) return;
    setState(() {
      _loadingReleases = true;
      _releaseFailed = false;
    });

    try {
      final page = await _service.fetchReleases(id, _page + 1);
      if (!mounted) return;
      setState(() {
        _page++;
        _releases.addAll(
          page.releases.where((release) => _releaseIds.add(release.id)),
        );
        _hasMore = page.hasMore && page.releases.isNotEmpty;
        _loadingReleases = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingReleases = false;
        _releaseFailed = true;
      });
    }
  }

  Future<void> _openSource(Uri source) async {
    try {
      if (await launchUrl(source, mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      // Show the same message when the device cannot handle the URL.
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Could not open MangaUpdates.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_started || _loading) {
      return const SliverToBoxAdapter(child: _PublicationLoading());
    }
    final publication = _publication;
    if (publication == null) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Text(
                _failed
                    ? 'Could not load publication data.'
                    : 'No matching series was found on MangaUpdates.',
                textAlign: TextAlign.center,
              ),
              if (_failed)
                TextButton(
                  onPressed: _loadPublication,
                  child: const Text('Try again'),
                ),
            ],
          ),
        ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
      sliver: SliverMainAxisGroup(
        slivers: [
          SliverToBoxAdapter(
            child: _PublicationSummary(
              publication: publication,
              onSource: _openSource,
            ),
          ),
          if (_releases.isNotEmpty)
            SliverList.separated(
              itemCount: _releases.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, index) =>
                  _ReleaseRow(release: _releases[index]),
            ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Center(
                child: switch ((_loadingReleases, _releaseFailed, _hasMore)) {
                  (true, _, _) => const _PublicationLoading(),
                  (_, true, _) => TextButton(
                    onPressed: () => _loadReleases(publication.id),
                    child: const Text('Retry release history'),
                  ),
                  (_, _, true) => OutlinedButton(
                    onPressed: () => _loadReleases(publication.id),
                    child: const Text('Load older releases'),
                  ),
                  _ when _releases.isEmpty => const Text(
                    'No releases recorded.',
                  ),
                  _ => const SizedBox.shrink(),
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PublicationSummary extends StatelessWidget {
  const _PublicationSummary({
    required this.publication,
    required this.onSource,
  });

  final MangaPublication publication;
  final ValueChanged<Uri> onSource;

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    final typography = Theme.of(context).textTheme;
    final source = publication.source;
    final facts = <(String, String)>[
      if (publication.serialization case final value?) ('Serialization', value),
      if (publication.latestChapter case final value?)
        ('Latest tracked chapter', value),
      if (publication.licensed case final licensed?)
        ('English license', licensed ? 'Officially licensed' : 'Unlicensed'),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (facts.isNotEmpty) ...[
          Text('Publication overview', style: typography.titleMedium),
          const SizedBox(height: 10),
          DecoratedBox(
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: colors.border),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (label, value) in facts)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            label,
                            style: typography.labelMedium?.copyWith(
                              color: colors.textMuted,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(value, style: typography.bodyMedium),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
        ],
        if (publication.publishers.isNotEmpty) ...[
          Text('Publishers', style: typography.titleMedium),
          const SizedBox(height: 4),
          for (final publisher in publication.publishers)
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: Icon(
                LucideIcons.building,
                size: 18,
                color: colors.textMuted,
              ),
              title: Text(publisher.name),
              subtitle: publisher.type == null ? null : Text(publisher.type!),
            ),
          const SizedBox(height: 12),
        ],
        Text('Release history', style: typography.titleMedium),
        if (source != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () => onSource(source),
              icon: const Icon(LucideIcons.external_link, size: 14),
              label: const Text('Data from MangaUpdates'),
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
            ),
          )
        else ...[
          const SizedBox(height: 5),
          Text(
            'Data from MangaUpdates',
            style: typography.bodySmall?.copyWith(color: colors.textMuted),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class _ReleaseRow extends StatelessWidget {
  const _ReleaseRow({required this.release});

  final MangaRelease release;

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    final text = Theme.of(context).textTheme;
    final labels = [
      if (release.volume case final volume?) 'Vol. $volume',
      if (release.chapter case final chapter?) 'Ch. $chapter',
    ];
    final date = release.date;
    final metadata = [
      if (date != null) MaterialLocalizations.of(context).formatShortDate(date),
      ...release.groups,
    ];
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      leading: Icon(LucideIcons.book_open, color: colors.accent, size: 18),
      title: Text(
        labels.isEmpty ? 'Release' : labels.join(' · '),
        style: text.titleSmall,
      ),
      subtitle: metadata.isEmpty
          ? null
          : Text(
              metadata.join(' · '),
              style: text.bodySmall?.copyWith(color: colors.textMuted),
            ),
    );
  }
}

class _PublicationLoading extends StatelessWidget {
  const _PublicationLoading();

  @override
  Widget build(BuildContext context) => const Center(
    child: Padding(
      padding: EdgeInsets.all(16),
      child: ThadamSpinner(size: 22, strokeWidth: 2),
    ),
  );
}
