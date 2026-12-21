part of 'shell.dart';

enum _SeriesSection {
  activity('Activity', 'No reading activity for this title yet.'),
  related('Related', 'No related titles found.'),
  similar('Similar', 'No similar titles found.'),
  stacks('Stacks', 'No public stacks for this title.'),
  news('News', 'No news for this title yet.');

  const _SeriesSection(this.label, this.empty);
  final String label, empty;
}

class _FeedPage extends StatefulWidget {
  const _FeedPage(this.section, {this.profile});
  final Json? profile;
  final _SeriesSection section;
  @override
  State<_FeedPage> createState() => _FeedPageState();
}

class _FeedPageState extends State<_FeedPage> {
  final feed = GlobalKey<_SeriesFeedState>();
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.thadamColors.background,
    appBar: _bar(
      context,
      widget.section == _SeriesSection.stacks
          ? 'Public stacks'
          : widget.section.label,
    ),
    body: ThadamRefreshIndicator(
      notificationPredicate: (notification) =>
          notification.depth == 0 &&
          (feed.currentState?.busy != true ||
              feed.currentState?.refreshing == true),
      onRefresh: () async {
        await feed.currentState?.load(reset: true);
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: _padding,
            sliver: _SeriesFeed(
              null,
              widget.section,
              profile: widget.profile,
              key: feed,
            ),
          ),
        ],
      ),
    ),
  );
}

class _SeriesFeed extends StatefulWidget {
  const _SeriesFeed(
    this.id,
    this.section, {
    this.relations = const [],
    this.profile,
    super.key,
  });
  final int? id;
  final List<Json> relations;
  final Json? profile;
  final _SeriesSection section;
  @override
  State<_SeriesFeed> createState() => _SeriesFeedState();
}

class _SeriesFeedState extends State<_SeriesFeed>
    with AutomaticKeepAliveClientMixin {
  final items = <Json>[];
  bool grid = true;
  late final relationNames = {
    for (final r in widget.relations)
      r['to_series_id'].toString(): r['relation_type']?.toString().replaceAll(
        '_',
        ' ',
      ),
  };
  String? cursor;
  int page = 1;
  bool busy = false, more = true, refreshing = false;
  bool retryRefresh = false;
  Object? error;
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load({bool reset = false}) async {
    if (busy || (!reset && !more)) return;
    setState(() {
      busy = true;
      refreshing = reset;
      error = null;
    });
    try {
      final requestPage = reset ? 1 : page;
      final path = widget.id == null ? '/v2' : '/v2/series/${widget.id}';
      final result = await switch (widget.section) {
        _SeriesSection.activity => mangaBaka.request(
          '/v2/my/activity',
          query: {
            if (widget.id != null) 'series_id': widget.id.toString(),
            if (!reset) 'cursor': ?cursor,
          },
        ),
        _SeriesSection.related => mangaBaka.request(
          '/v2/series/batch',
          query: {
            'id': relationNames.keys
                .skip((requestPage - 1) * 50)
                .take(50)
                .toList(),
          },
        ),
        _SeriesSection.similar => mangaBaka.request(
          '$path/similar',
          query: {..._ratings, 'limit': '24'},
        ),
        _SeriesSection.stacks => mangaBaka.request(
          '$path/stacks',
          query: {
            ..._ratings,
            'page': '$requestPage',
            if (widget.id != null) 'spoilers': 'exclude',
          },
        ),
        _SeriesSection.news => mangaBaka.request('$path/news'),
      };
      if (!mounted) return;
      if (reset) {
        items.clear();
        page = 1;
        cursor = null;
      }
      final pagination = object(result['pagination']);
      final data = rows(result['data']);
      more = false;
      switch (widget.section) {
        case _SeriesSection.activity:
          items.addAll(
            data.where(
              (row) => widget.id == null
                  ? row['kind'] == 'bulk' ||
                        (row['kind'] == 'series' &&
                            _allowed(object(row['series'])))
                  : row['kind'] == 'series' &&
                        row['series']?['id'] == widget.id,
            ),
          );
          final next = pagination['cursor'] as String?;
          more = pagination['more'] == true && next != null && next != cursor;
          cursor = next;
        case _SeriesSection.stacks:
          items.addAll(data.where(_allowed));
          more = pagination['next'] != null && data.isNotEmpty;
          page++;
        case _SeriesSection.related:
          for (final series in data.where(_allowed)) {
            items.add({
              'series': series,
              'note': relationNames[series['id'].toString()],
            });
          }
          more = page * 50 < relationNames.length;
          page++;
        case _SeriesSection.similar:
          items.addAll(
            data.where(
              (row) => row['series'] != null && _allowed(row['series']),
            ),
          );
        case _SeriesSection.news:
          items.addAll(data.where(_allowedNews));
      }
    } catch (e) {
      more = true;
      retryRefresh = reset;
      error = e;
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
          refreshing = false;
        });
      }
    }
  }

  Widget row(Json item) => switch (widget.section) {
    _SeriesSection.activity => _ReadingSession(
      item,
      profile: widget.profile,
      showSeries: widget.id == null,
    ),
    _SeriesSection.stacks => _stackTile(context, item),
    _SeriesSection.related ||
    _SeriesSection.similar => _card(context, item, grid: false),
    _SeriesSection.news => _newsCard(context, item),
  };

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final stacks = widget.section == _SeriesSection.stacks;
    final related = widget.section == _SeriesSection.related;
    final toggle =
        items.isNotEmpty &&
        (stacks || related || widget.section == _SeriesSection.similar);
    return SliverMainAxisGroup(
      slivers: [
        if (toggle)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: ThadamIconToggle(
                  first: (LucideIcons.layout_grid, 'Grid view'),
                  second: (LucideIcons.list, 'List view'),
                  firstSelected: grid,
                  onChanged: (v) => setState(() => grid = v),
                ),
              ),
            ),
          ),
        if (toggle && grid)
          _FeedGrid(items, stacks: stacks, showNotes: related)
        else
          SliverList.builder(
            itemCount: items.length,
            itemBuilder: (context, index) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: row(items[index]),
            ),
          ),
        if (!refreshing)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: busy
                    ? const ThadamSpinner()
                    : error != null
                    ? _retry(error, () => load(reset: retryRefresh))
                    : more
                    ? TextButton(
                        onPressed: load,
                        child: const Text('Load more'),
                      )
                    : items.isEmpty
                    ? Text(
                        widget.id == null
                            ? 'No ${widget.section.label.toLowerCase()} yet.'
                            : widget.section.empty,
                        style: TextStyle(color: context.thadamColors.textMuted),
                      )
                    : const SizedBox.shrink(),
              ),
            ),
          ),
      ],
    );
  }
}

class _ReadingSession extends StatelessWidget {
  const _ReadingSession(this.session, {required this.showSeries, this.profile});
  final Json? profile;
  final bool showSeries;
  final Json session;
  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    final series = object(session['series']);
    final state = object(session['state']);
    final before = _states[state['from']];
    final after = _states[state['to']];
    final progress = object(session['progress']);
    final changes = <String>[
      if (session['kind'] == 'bulk')
        "${session['series_count']} titles ${session['action']}",
      if (state.isNotEmpty)
        if (after == null)
          'Removed from library'
        else if (before == null)
          'Added to $after'
        else
          '$before → $after',
      for (final pair in {
        'Chapters': progress['chapter'],
        'Volumes': progress['volume'],
        'Rating': session['rating'],
      }.entries)
        if (pair.value != null)
          "${pair.key}   ${pair.value['from'] ?? '—'} → ${pair.value['to'] ?? '—'}",
    ];
    final timestamp = session['ended_at'] ?? session['started_at'];
    final color = switch (state['to']) {
      'plan_to_read' => colors.info,
      'completed' => colors.textMuted,
      'paused' => colors.warning,
      'dropped' => colors.error,
      'considering' => colors.accent,
      _ => state.isNotEmpty && after == null ? colors.error : colors.success,
    };
    return ActivitySurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ActivityHeader(
            name:
                profile?['nickname'] ?? profile?['preferred_username'] ?? 'You',
            avatar: profile?['picture'],
            createdAt: DateTime.tryParse(
              timestamp?.toString() ?? '',
            )?.toLocal(),
            isPrivate: session['is_private'] == true,
          ),
          const SizedBox(height: 12),
          ActivityStatusBand(
            color: color,
            child: Text(
              changes.isEmpty ? 'Library updated' : changes.join('\n'),
            ),
          ),
          if (showSeries && series.isNotEmpty) ...[
            const SizedBox(height: 8),
            ActivityMediaTile(
              media: _item(series),
              onTap: () => _open(context, _Details(series)),
            ),
          ],
        ],
      ),
    );
  }
}

class _FeedGrid extends StatelessWidget {
  const _FeedGrid(this.items, {this.stacks = false, this.showNotes = false});
  final List<Json> items;
  final bool stacks, showNotes;
  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.crossAxisExtent;
      final columns = SettingsManager().resolvedBrowseGridColumnCount;
      final count = stacks
          ? (width / 170).round().clamp(1, 5)
          : columns > 0
          ? columns
          : (width / 115).round().clamp(2, 7);
      final height = stacks
          ? _stackHeight(context)
          : (width - (count - 1) * 12) / count / BrowseMediaCard.posterRatio +
                BrowseMediaCard.titleHeight(context) +
                6;
      return SliverGrid.builder(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: count,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          mainAxisExtent:
              height +
              (showNotes
                  ? MediaQuery.textScalerOf(context).scale(12) * 1.6
                  : 0),
        ),
        itemCount: items.length,
        itemBuilder: (context, index) {
          final item = items[index];
          if (stacks) return _stackCard(context, item);
          if (!showNotes) return _card(context, item);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _card(context, item)),
              Text(
                item['note'] ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.sans(
                  fontSize: 12,
                  color: context.thadamColors.accent,
                ),
              ),
            ],
          );
        },
      );
    },
  );
}
