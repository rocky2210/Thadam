import 'package:thadam/core/di/service_locator.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/widgets/design/thadam_refresh_indicator.dart';
import 'package:thadam/core/widgets/design/thadam_spinner.dart';
import 'package:thadam/core/widgets/design/thadam_media_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

import 'editorial_detail_screen.dart';
import 'editorial_entry.dart';
import 'editorial_service.dart';

class EditorialScreen extends StatelessWidget {
  const EditorialScreen({super.key});

  @override
  Widget build(BuildContext context) => EditorialTabs(
    title: 'News & Articles',
    feeds: [
      for (final feed in EditorialFeed.values)
        EditorialFeedList(
          label: feed.label,
          fetch: (page, refresh) => getIt<EditorialService>().fetchPage(
            feed,
            page: page,
            refresh: refresh,
          ),
          open: (context, entry) => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => EditorialDetailScreen(feed: feed, entry: entry),
            ),
          ),
        ),
    ],
  );
}

class EditorialTabs extends StatelessWidget {
  const EditorialTabs({super.key, required this.title, required this.feeds});
  final String title;
  final List<EditorialFeedList> feeds;
  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    return DefaultTabController(
      length: feeds.length,
      child: Scaffold(
        appBar: AppBar(
          title: Text(title),
          bottom: TabBar(
            indicatorColor: colors.accent,
            labelColor: colors.accent,
            unselectedLabelColor: colors.textMuted,
            tabs: [for (final feed in feeds) Tab(text: feed.label)],
          ),
        ),
        body: SafeArea(top: false, child: TabBarView(children: feeds)),
      ),
    );
  }
}

class EditorialFeedList extends StatefulWidget {
  const EditorialFeedList({
    super.key,
    required this.label,
    required this.fetch,
    required this.open,
  });

  final String label;
  final Future<EditorialPage> Function(int page, bool refresh) fetch;
  final void Function(BuildContext context, EditorialEntry entry) open;

  @override
  State<EditorialFeedList> createState() => _EditorialFeedListState();
}

class _EditorialFeedListState extends State<EditorialFeedList>
    with AutomaticKeepAliveClientMixin<EditorialFeedList> {
  bool _refreshing = false;
  final _entries = <int, EditorialEntry>{};
  var _page = 0;
  var _hasMore = true;
  var _loading = false;
  var _failed = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool refresh = false}) async {
    if (_loading) return;
    final page = refresh ? 1 : _page + 1;
    setState(() {
      _loading = true;
      _refreshing = refresh;
      _failed = false;
    });

    try {
      final result = await widget.fetch(page, refresh);
      if (!mounted) return;
      setState(() {
        if (refresh) _entries.clear();
        for (final entry in result.entries) {
          _entries[entry.id] = entry;
        }
        _page = page;
        _hasMore = result.hasNextPage;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = !refresh || _entries.isEmpty;
      });
      if (refresh && _entries.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not refresh the feed.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final entries = _entries.values.toList(growable: false);
    final label = widget.label.toLowerCase();
    return ThadamRefreshIndicator(
      onRefresh: () => _load(refresh: true),
      child: CustomScrollView(
        primary: false,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          if (entries.isEmpty &&
              !(_loading && _refreshing) &&
              (_page == 0 || !_hasMore))
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: _loading
                    ? const ThadamSpinner()
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _failed
                                ? 'Could not load $label.'
                                : 'No $label found.',
                          ),
                          if (_failed)
                            TextButton(
                              onPressed: () => _load(),
                              child: const Text('Try again'),
                            ),
                        ],
                      ),
              ),
            )
          else ...[
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              sliver: SliverList.separated(
                itemCount: entries.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final entry = entries[index];
                  return EditorialCard(
                    entry: entry,
                    onTap: () => widget.open(context, entry),
                  );
                },
              ),
            ),
            if (!(_loading && _refreshing))
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Center(
                    child: _loading
                        ? const ThadamSpinner()
                        : _hasMore
                        ? OutlinedButton(
                            onPressed: () => _load(),
                            child: Text(
                              _failed ? 'Retry loading more' : 'Load more',
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class EditorialCard extends StatelessWidget {
  const EditorialCard({super.key, required this.entry, required this.onTap});

  final EditorialEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    final text = Theme.of(context).textTheme;
    final image = entry.image;
    final metadata = editorialMetadata(context, entry);

    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: colors.border),
        borderRadius: BorderRadius.circular(16),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              if (image != null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: ThadamMediaImage(
                    isAdult: entry.isAdult,
                    imageUrl: image.toString(),
                    width: 68,
                    height: 78,
                    memCacheWidth: (68 * MediaQuery.devicePixelRatioOf(context))
                        .ceil(),
                    fit: BoxFit.cover,
                    errorWidget: (_, _, _) => SizedBox(
                      width: 68,
                      height: 78,
                      child: Icon(
                        LucideIcons.newspaper,
                        color: colors.textMuted,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (metadata.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        metadata,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.labelSmall?.copyWith(
                          color: colors.textMuted,
                        ),
                      ),
                    ],
                    if (entry.excerpt case final excerpt?) ...[
                      const SizedBox(height: 4),
                      Text(
                        excerpt,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall?.copyWith(
                          color: colors.textMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                LucideIcons.chevron_right,
                size: 16,
                color: colors.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
