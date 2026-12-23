part of 'shell.dart';

class _Calendar extends StatefulWidget {
  const _Calendar();
  @override
  State<_Calendar> createState() => _CalendarState();
}

class _CalendarState extends State<_Calendar> with _StreamingCards<_Calendar> {
  static const days = [
    'monday',
    'tuesday',
    'wednesday',
    'thursday',
    'friday',
    'saturday',
    'sunday',
  ];
  final _searchController = TextEditingController();
  String _search = '';
  bool _searchOpen = false,
      _myShowsOnly = false,
      _premieresOnly = false,
      _weekView = false;
  DateTime get _now => DateTime.now();
  DateTime _selectedDate = DateUtils.dateOnly(DateTime.now());
  late DateTime _railAnchor = _selectedDate;
  DateTime _offsetDay(DateTime d, int n) =>
      DateTime(d.year, d.month, d.day + n);
  String get _dayLabel =>
      MaterialLocalizations.of(context).formatMediumDate(_selectedDate);
  final trackedIds = <int>{};
  final unknown = <int>{};
  late Future<List<Json>> schedule = fetch();
  Timer? _clock;
  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted && TickerMode.of(context)) setState(() {});
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _toggleSearch() => setState(() {
    _searchOpen = !_searchOpen;
    _searchController.clear();
    _search = '';
  });
  void _selectDate(DateTime d, {bool moveRail = true}) => setState(() {
    _selectedDate = d;
    if (moveRail) _railAnchor = d;
  });
  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(1900),
      lastDate: DateTime(2200),
    );
    if (mounted && d != null) _selectDate(d);
  }

  void _shareSchedule(List<AiringScheduleItem> items) {
    SharePlus.instance.share(
      ShareParams(
        text: [
          'MyAnimeList · $_dayLabel',
          for (final i in items)
            '${MaterialLocalizations.of(context).formatShortDate(i.airDateTime)} · ${i.media.title}',
        ].join('\n'),
      ),
    );
  }

  Future<List<Json>> fetch() async {
    final all = <int, Json>{};
    for (int page = 1; mounted; page++) {
      final result = await catalog.get(
        'schedules',
        query: {..._safe, 'page': '$page', 'limit': '100'},
      );
      final before = all.length;
      for (final row in rows(result['data'])) {
        if (row['mal_id'] is int) all[row['mal_id']] = row;
      }
      if (result['pagination']?['has_next_page'] != true ||
          before == all.length) {
        break;
      }
    }
    if (mounted) {
      trackCards(
        all.values
            .map((r) => _item(r, true))
            .where((item) => SettingsManager().allowsMedia(item.isAdult)),
        reset: true,
      );
    }
    return all.values.toList();
  }

  Future<void> refresh() async {
    catalog.clear();
    setState(() {
      schedule = fetch();
    });
    try {
      await schedule;
    } catch (_) {
      /* Rendered below. */
    }
  }

  // Project recurring Japanese broadcast slots onto local dates.
  List<AiringScheduleItem> slots(List<Json> data) {
    unknown.clear();
    final out = <AiringScheduleItem>[];
    for (final row in data) {
      final media = withServices(_item(row, true));
      if (!SettingsManager().allowsMedia(media.isAdult)) continue;
      final broadcast = object(row['broadcast']);
      final day = days.indexWhere(
        (d) => (broadcast['day'] ?? '').toString().toLowerCase().startsWith(d),
      );
      if (day < 0) continue;
      final clock = RegExp(
        r'^(\d{1,2}):(\d{2})',
      ).firstMatch(broadcast['time'] ?? '');
      final first = DateTime.tryParse(row['aired']?['from'] ?? '');
      final last = DateTime.tryParse(row['aired']?['to'] ?? '');
      final base = _offsetDay(_selectedDate, day + 1 - _selectedDate.weekday);
      for (final delta in [-14, -7, 0, 7, 14]) {
        final jp = _offsetDay(base, delta);
        final debut = first != null && DateUtils.isSameDay(jp, first);
        if ((_premieresOnly && !debut) ||
            (first != null && jp.isBefore(DateUtils.dateOnly(first))) ||
            (last != null && jp.isAfter(DateUtils.dateOnly(last)))) {
          continue;
        }
        final local = clock == null
            ? jp
            : DateTime.utc(
                jp.year,
                jp.month,
                jp.day,
                int.parse(clock[1]!) - 9,
                int.parse(clock[2]!),
              ).toLocal();
        if (local.isBefore(_offsetDay(_railAnchor, -3)) ||
            !local.isBefore(_offsetDay(_selectedDate, 7))) {
          continue;
        }
        if (clock == null) unknown.add(media.id);
        out.add(
          AiringScheduleItem(
            id: media.id,
            airingAt: local.millisecondsSinceEpoch ~/ 1000,
            episode: debut ? 1 : 0,
            media: media,
            genres: [
              for (final g in rows(row['genres']))
                if (g['name'] is String) g['name'],
            ],
          ),
        );
      }
    }
    return out..sort((a, b) => a.airingAt.compareTo(b.airingAt));
  }

  Widget _releaseCard(AiringScheduleItem item, {bool compact = false}) =>
      ScheduleReleaseCard(
        item: item,
        now: _now,
        compact: compact,
        timeUnknown: unknown.contains(item.id),
        onTap: () => _details(context, item.media),
      );
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: malClient.changes,
    builder: (context, _, _) => FutureBuilder<List<Json>>(
      future: malClient.connected ? malClient.library(true) : null,
      builder: (context, list) => FutureBuilder<List<Json>>(
        future: schedule,
        builder: (context, snapshot) {
          final colors = context.thadamColors;
          trackedIds
            ..clear()
            ..addAll([
              for (final r in list.data ?? <Json>[]) r['node']['id'] as int,
            ]);
          final available = slots(snapshot.data ?? []);
          final visible = available
              .where(
                (i) =>
                    !i.airDateTime.isBefore(_selectedDate) &&
                    i.airDateTime.isBefore(
                      _offsetDay(_selectedDate, _weekView ? 7 : 1),
                    ) &&
                    i.media.title.toLowerCase().contains(_search),
              )
              .toList();
          final tracked = visible
              .where((i) => trackedIds.contains(i.media.id))
              .toList();
          final allReleases = _myShowsOnly ? tracked : visible;
          final releases = _myShowsOnly
              ? tracked
              : colors.minimal
              ? visible
                    .where((item) => !trackedIds.contains(item.media.id))
                    .toList()
              : visible;
          return Scaffold(
            backgroundColor: colors.background,
            body: ThadamRefreshIndicator(
              onRefresh: refresh,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverAppBar(
                    pinned: true,
                    automaticallyImplyLeading: false,
                    toolbarHeight: colors.minimal ? 64 : 76,
                    titleSpacing: 16,
                    backgroundColor: colors.minimal
                        ? colors.surface
                        : colors.background,
                    surfaceTintColor: Colors.transparent,
                    title: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Calendar',
                          style: AppTypography.sans(
                            color: colors.text,
                            fontSize: AppTypography.pageTitleSize(
                              colors.minimal,
                            ),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          _dayLabel,
                          style: AppTypography.sans(
                            color: colors.textMuted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                    actions: [
                      IconButton(
                        tooltip: 'Choose date',
                        icon: const Icon(LucideIcons.calendar),
                        onPressed: _pickDate,
                      ),
                      IconButton(
                        tooltip: _searchOpen
                            ? 'Close search'
                            : 'Search releases',
                        icon: Icon(
                          _searchOpen ? LucideIcons.x : LucideIcons.search,
                        ),
                        onPressed: _toggleSearch,
                      ),
                      IconButton(
                        tooltip: 'Share releases',
                        icon: const Icon(LucideIcons.share_2),
                        onPressed: allReleases.isEmpty
                            ? null
                            : () => _shareSchedule(allReleases),
                      ),
                      const SizedBox(width: 5),
                    ],
                  ),
                  SliverToBoxAdapter(child: _dateRail(colors, available)),
                  if (_searchOpen)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                        child: ThadamSearchField(
                          hint: 'Search releases...',
                          controller: _searchController,

                          onChanged: (value) => setState(
                            () => _search = value.trim().toLowerCase(),
                          ),
                          onClear: _searchController.text.isEmpty
                              ? null
                              : () {
                                  _searchController.clear();
                                  setState(() => _search = '');
                                },
                        ),
                      ),
                    ),
                  SliverToBoxAdapter(child: _filters(tracked.length)),

                  if (list.hasError)
                    SliverToBoxAdapter(
                      child: Center(
                        child: TextButton(
                          onPressed: () {
                            unawaited(
                              malClient
                                  .library(true, refresh: true)
                                  .then<void>((_) {}, onError: (Object _) {}),
                            );
                            setState(() {});
                          },
                          child: const Text('Could not load My Shows. Retry'),
                        ),
                      ),
                    ),
                  if (snapshot.hasError)
                    SliverToBoxAdapter(child: _retry(snapshot.error, refresh))
                  else if (!snapshot.hasData)
                    const SliverToBoxAdapter(
                      child: Center(child: ThadamSpinner()),
                    )
                  else if (releases.isEmpty && tracked.isEmpty)
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.all(32),
                        child: Center(child: Text('No matching broadcasts')),
                      ),
                    )
                  else ...[
                    if (!_myShowsOnly && tracked.isNotEmpty) ...[
                      SliverToBoxAdapter(
                        child: _sectionHeader(
                          colors,
                          'My Shows',
                          tracked.length,
                        ),
                      ),
                      if (colors.minimal)
                        SliverList.builder(
                          itemCount: tracked.length,
                          itemBuilder: (context, index) => Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: _releaseCard(tracked[index]),
                          ),
                        )
                      else
                        SliverToBoxAdapter(child: _myShowsRail(tracked)),
                    ],
                    if (releases.isNotEmpty)
                      SliverToBoxAdapter(
                        child: _sectionHeader(
                          colors,
                          _myShowsOnly
                              ? 'My Shows'
                              : colors.minimal && tracked.isNotEmpty
                              ? 'Other releases'
                              : 'All releases',
                          releases.length,
                        ),
                      ),
                    SliverList.builder(
                      itemCount: releases.length,
                      itemBuilder: (context, i) {
                        final item = releases[i];
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (_weekView &&
                                  (i == 0 ||
                                      !DateUtils.isSameDay(
                                        item.airDateTime,
                                        releases[i - 1].airDateTime,
                                      )))
                                _heading(
                                  context,
                                  MaterialLocalizations.of(
                                    context,
                                  ).formatMediumDate(item.airDateTime),
                                ),
                              _releaseCard(item),
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                  SliverToBoxAdapter(
                    child: SizedBox(height: context.bottomBarPadding),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ),
  );
  Widget _dateRail(
    ThadamColors colors,
    Iterable<AiringScheduleItem> available,
  ) {
    final counts = <DateTime, int>{};
    for (final item in available) {
      if (!trackedIds.contains(item.media.id)) continue;
      counts.update(
        DateUtils.dateOnly(item.airDateTime),
        (count) => count + 1,
        ifAbsent: () => 1,
      );
    }
    final height = (MediaQuery.textScalerOf(context).scale(14) - 14).clamp(
      0.0,
      25.0,
    );
    return SizedBox(
      height: colors.minimal
          ? 46 + MediaQuery.textScalerOf(context).scale(40)
          : 88 + height,
      child: ListView.separated(
        key: ValueKey(_railAnchor),
        padding: const EdgeInsets.fromLTRB(16, 7, 16, 8),
        scrollDirection: Axis.horizontal,
        itemCount: 9,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final date = _offsetDay(_railAnchor, index - 3);
          final selected = DateUtils.isSameDay(date, _selectedDate);
          final count = counts[date];
          if (colors.minimal) {
            return MinimalCalendarDay(
              date: date,
              selected: selected,
              count: count,
              onTap: () =>
                  _selectDate(date, moveRail: index == 0 || index == 8),
            );
          }
          final foreground = selected ? colors.onAccent : colors.text;
          final localizations = MaterialLocalizations.of(context);
          return Semantics(
            button: true,
            selected: selected,
            label: localizations.formatMediumDate(date),
            child: SizedBox(
              width: 60,
              child: Material(
                color: selected ? colors.accent : colors.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(
                    color: selected ? colors.accent : colors.border,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () =>
                      _selectDate(date, moveRail: index == 0 || index == 8),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        localizations.narrowWeekdays[date.weekday % 7],
                        style: AppTypography.sans(
                          color: foreground,
                          fontSize: 12,
                        ),
                      ),
                      Text(
                        '${date.day}',
                        style: AppTypography.display(
                          color: foreground,
                          fontSize: 19,
                        ),
                      ),
                      if (count != null)
                        Text(
                          '$count',
                          style: AppTypography.sans(
                            color: foreground,
                            fontSize: 10,
                          ),
                        )
                      else if (DateUtils.isSameDay(date, _now))
                        Icon(LucideIcons.circle, size: 7, color: foreground),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _filters(int trackedCount) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
    child: Wrap(
      spacing: 7,
      runSpacing: 7,
      children: [
        if (malClient.connected)
          ThadamOutlineChip(
            label: 'My Shows $trackedCount',
            vibrant: true,
            selected: _myShowsOnly,
            onTap: () => setState(() => _myShowsOnly = !_myShowsOnly),
          ),
        ThadamOutlineChip(
          label: 'Premieres',
          vibrant: true,
          selected: _premieresOnly,
          onTap: () => setState(() => _premieresOnly = !_premieresOnly),
        ),
        ThadamOutlineChip(
          label: 'Week',
          vibrant: true,
          selected: _weekView,
          onTap: () {
            setState(() {
              _weekView = !_weekView;
            });
          },
        ),
      ],
    ),
  );

  Widget _sectionHeader(ThadamColors colors, String label, int count) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        child: Row(
          children: [
            Flexible(
              child: Text(
                label,
                style: AppTypography.display(color: colors.text, fontSize: 16),
              ),
            ),
            const SizedBox(width: 8),
            DecoratedBox(
              decoration: BoxDecoration(
                color: colors.accent.withValues(alpha: .12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                child: Text(
                  '$count',
                  style: AppTypography.sans(color: colors.accent, fontSize: 11),
                ),
              ),
            ),
            Expanded(child: Divider(indent: 10, color: colors.border)),
          ],
        ),
      );

  Widget _myShowsRail(List<AiringScheduleItem> tracked) => LayoutBuilder(
    builder: (context, constraints) => SizedBox(
      height:
          142 +
          (MediaQuery.textScalerOf(context).scale(14) - 14).clamp(0.0, 55.0) *
              4,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: tracked.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) => SizedBox(
          width: (constraints.maxWidth - 44).clamp(0.0, 300.0),
          child: _releaseCard(tracked[index], compact: true),
        ),
      ),
    ),
  );
}
