import 'dart:async';

import 'package:thadam/core/di/service_locator.dart';
import 'package:thadam/core/network/anilist_client.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/theme/app_typography.dart';
import 'package:thadam/core/widgets/thadam_snack_bar.dart';
import 'package:thadam/core/widgets/design/thadam_nav.dart';
import 'package:thadam/core/widgets/design/thadam_outline_chip.dart';
import 'package:thadam/core/widgets/design/thadam_refresh_indicator.dart';
import 'package:thadam/core/widgets/design/thadam_search_field.dart';
import 'package:thadam/features/calendar/models/schedule_models.dart';
import 'package:thadam/features/calendar/services/schedule_service.dart';
import 'package:thadam/features/calendar/widgets/schedule_release_card.dart';
import 'package:thadam/features/detail/screens/media_detail_screen.dart';
import 'package:thadam/features/list/services/anime_list_service.dart';
import 'package:flutter/material.dart';
import 'package:thadam/core/widgets/design/thadam_spinner.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:share_plus/share_plus.dart';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  final _service = getIt<ScheduleService>();
  final _animeList = getIt<AnimeListService>();
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();
  final _scrollController = ScrollController();
  final _progressUpdates = <int, Map<String, dynamic>>{};
  final _savingEntries = <int>{};
  List<AiringScheduleItem> _items = const [];
  DateTime _now = DateTime.now();
  late DateTime _selectedDate = DateUtils.dateOnly(_now);
  late DateTime _railAnchor = _selectedDate;
  Timer? _clock;
  int _request = 0;
  bool _loading = true;
  bool _failed = false;
  bool _myShowsOnly = false;
  bool _premieresOnly = false;
  bool _weekView = false;
  bool _searchOpen = false;
  String _search = '';

  @override
  void initState() {
    super.initState();
    _animeList.progressChanges.addListener(_applyListProgress);
    _fetchSchedule();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (TickerMode.of(context)) {
      _now = DateTime.now();
      _clock ??= Timer.periodic(const Duration(minutes: 1), (_) {
        if (mounted) setState(() => _now = DateTime.now());
      });
    } else {
      _clock?.cancel();
      _clock = null;
    }
  }

  @override
  void dispose() {
    _clock?.cancel();
    _animeList.progressChanges.removeListener(_applyListProgress);
    _scrollController.dispose();
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  DateTime _offsetDay(DateTime day, int offset) =>
      DateTime(day.year, day.month, day.day + offset);

  String get _dayLabel {
    final localizations = MaterialLocalizations.of(context);
    if (_weekView) {
      return '${localizations.formatShortMonthDay(_selectedDate)} – '
          '${localizations.formatShortMonthDay(_offsetDay(_selectedDate, 6))}';
    }
    if (DateUtils.isSameDay(_selectedDate, _now)) return 'Today';
    return localizations.formatMediumDate(_selectedDate);
  }

  Future<void> _fetchSchedule({bool refresh = false}) async {
    final request = ++_request;
    final start = _selectedDate;
    final end = _offsetDay(start, _weekView ? 7 : 1);
    final previousUpdates = refresh ? Map.of(_progressUpdates) : null;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final items = await _service.fetchRange(
        start,
        end,
        refresh: refresh,
        onCached: (items) {
          if (mounted && request == _request && _items.isEmpty) {
            setState(() => _items = items);
          }
        },
      );
      if (!mounted || request != _request) return;
      setState(() {
        if (previousUpdates != null) {
          _progressUpdates.removeWhere(
            (id, value) => identical(value, previousUpdates[id]),
          );
        }
        _items = items;
        _now = DateTime.now();
        _loading = false;
      });
    } catch (_) {
      if (!mounted || request != _request) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  void _selectDate(DateTime date, {bool moveRail = false}) {
    if (DateUtils.isSameDay(date, _selectedDate)) return;
    _resetScroll();
    setState(() {
      _selectedDate = DateUtils.dateOnly(date);
      if (moveRail) _railAnchor = _selectedDate;
      _items = const [];
    });
    _fetchSchedule();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(1970),
      lastDate: DateTime(_now.year + 3),
      helpText: 'Jump to date',
    );
    if (picked != null && mounted) _selectDate(picked, moveRail: true);
  }

  void _resetScroll() {
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
  }

  void _toggleSearch() {
    if (_searchOpen) {
      _searchFocus.unfocus();
      _searchController.clear();
      setState(() {
        _search = '';
        _searchOpen = false;
      });
      return;
    }
    _resetScroll();
    setState(() => _searchOpen = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _searchOpen) _searchFocus.requestFocus();
    });
  }

  void _applyListProgress() {
    final change = _animeList.progressChanges.value;
    if (change == null || change.viewerId != getIt<AnilistClient>().viewerId) {
      return;
    }
    setState(() => _progressUpdates[change.entryId] = change.saved);
  }

  String? _statusOf(AiringScheduleItem item) =>
      _progressUpdates[item.entryId]?['status'] as String? ??
      item.media.userStatus;

  int? _progressOf(AiringScheduleItem item) =>
      _progressUpdates[item.entryId]?['progress'] as int? ?? item.progress;

  bool _canMarkWatched(AiringScheduleItem item) {
    final status = _statusOf(item);
    return !_loading &&
        !_failed &&
        item.entryId != null &&
        (status == 'CURRENT' || status == 'REPEATING') &&
        !item.airDateTime.isAfter(_now) &&
        item.episode == (_progressOf(item) ?? 0) + 1;
  }

  Future<void> _markWatched(AiringScheduleItem item) async {
    final viewerId = getIt<AnilistClient>().viewerId;
    if (viewerId == null || !_canMarkWatched(item)) return;
    final entryId = item.entryId!;
    if (_savingEntries.contains(entryId)) return;
    setState(() => _savingEntries.add(entryId));

    try {
      final total = item.media.episodes;
      final saved = await _animeList.updateProgress(
        entryId: entryId,
        progress: item.episode,
        status: total != null && item.episode >= total ? 'COMPLETED' : null,
      );
      if (!mounted || getIt<AnilistClient>().viewerId != viewerId) return;
      final progress = saved['progress'] as int? ?? item.episode;
      ScaffoldMessenger.of(context).showSnackBar(
        ThadamSnackBar(
          content: Text('${item.media.title} · Episode $progress updated'),
        ),
      );
    } catch (_) {
      if (!mounted || getIt<AnilistClient>().viewerId != viewerId) return;
      ScaffoldMessenger.of(context).showSnackBar(
        ThadamSnackBar(content: Text('Could not update ${item.media.title}')),
      );
    } finally {
      if (mounted) setState(() => _savingEntries.remove(entryId));
    }
  }

  Future<void> _shareSchedule(List<AiringScheduleItem> items) async {
    final localizations = MaterialLocalizations.of(context);
    final use24Hour = MediaQuery.alwaysUse24HourFormatOf(context);
    final origin = context.findRenderObject();
    final entries = [
      _dayLabel,
      for (final item in items)
        '${_weekView ? '${localizations.formatShortMonthDay(item.airDateTime)} · ' : ''}'
            '${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(item.airDateTime), alwaysUse24HourFormat: use24Hour)}'
            ' · ${item.media.title} · EP ${item.episode}',
    ];
    await SharePlus.instance.share(
      ShareParams(
        text: entries.join('\n'),
        subject: 'Thadam airing schedule',
        sharePositionOrigin: origin is RenderBox && origin.hasSize
            ? origin.localToGlobal(Offset.zero) & origin.size
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: SettingsManager(),
    builder: (context, _) => _buildCalendar(context),
  );

  Widget _buildCalendar(BuildContext context) {
    final colors = context.thadamColors;
    final settings = SettingsManager();
    final available = _items.where(
      (item) => settings.allowsMedia(item.media.isAdult),
    );
    final matching = available
        .where(
          (item) =>
              (!_premieresOnly || item.episode == 1) &&
              (_search.isEmpty ||
                  item.media.title.toLowerCase().contains(_search)),
        )
        .toList();
    final tracked = matching.where((item) => _statusOf(item) != null).toList();
    final allReleases = _myShowsOnly ? tracked : matching;
    final releases = _myShowsOnly
        ? tracked
        : colors.minimal
        ? matching.where((item) => _statusOf(item) == null).toList()
        : matching;

    return Scaffold(
      backgroundColor: colors.background,
      body: ThadamRefreshIndicator(
        onRefresh: () => _fetchSchedule(refresh: true),
        child: CustomScrollView(
          controller: _scrollController,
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
                      fontSize: AppTypography.pageTitleSize(colors.minimal),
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
                  tooltip: _searchOpen ? 'Close search' : 'Search releases',
                  icon: Icon(_searchOpen ? LucideIcons.x : LucideIcons.search),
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
                    focusNode: _searchFocus,
                    onChanged: (value) =>
                        setState(() => _search = value.trim().toLowerCase()),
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
            if (_loading && _items.isEmpty)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: ThadamSpinner()),
                ),
              )
            else ...[
              if (_failed)
                SliverToBoxAdapter(
                  child: Center(
                    child: TextButton.icon(
                      onPressed: () => _fetchSchedule(refresh: true),
                      icon: const Icon(LucideIcons.refresh_cw),
                      label: const Text('Could not load releases. Retry'),
                    ),
                  ),
                ),
              if (allReleases.isEmpty && !_failed)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Center(
                      child: Text(
                        _search.isNotEmpty || _premieresOnly || _myShowsOnly
                            ? 'No releases match these filters'
                            : 'No releases on this date',
                        textAlign: TextAlign.center,
                        style: AppTypography.sans(
                          color: colors.textMuted,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ),
                ),
              if (!_myShowsOnly && tracked.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: _sectionHeader(colors, 'My Shows', tracked.length),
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
              if (releases.isNotEmpty) ...[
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
                ..._releaseGroups(colors, releases),
              ],
            ],
            SliverToBoxAdapter(
              child: SizedBox(height: context.bottomBarPadding),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dateRail(
    ThadamColors colors,
    Iterable<AiringScheduleItem> available,
  ) {
    final counts = <DateTime, int>{};
    for (final item in available) {
      if (_statusOf(item) == null) continue;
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
            _resetScroll();
            setState(() {
              _weekView = !_weekView;
              _items = const [];
            });
            _fetchSchedule();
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

  Widget _releaseCard(AiringScheduleItem item, {bool compact = false}) {
    final viewerId = getIt<AnilistClient>().viewerId;
    final progress = _progressOf(item);
    final status = item.media.userStatus;
    return ScheduleReleaseCard(
      key: ValueKey(item.id),
      item: item,
      now: _now,
      compact: compact,
      progress: progress,
      saving: _savingEntries.contains(item.entryId),
      onMarkWatched: _canMarkWatched(item) ? () => _markWatched(item) : null,
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => MediaDetailScreen(
            mediaId: item.media.id,
            initialItem: item.media,
            initialProgress: status != null && progress != null
                ? (
                    viewerId: viewerId,
                    status: status,
                    progress: progress,
                    volumes: null,
                  )
                : null,
          ),
        ),
      ),
    );
  }

  List<Widget> _releaseGroups(
    ThadamColors colors,
    List<AiringScheduleItem> releases,
  ) {
    final groups = <String, List<AiringScheduleItem>>{};
    if (_weekView) {
      final localizations = MaterialLocalizations.of(context);
      for (final item in releases) {
        final label = localizations.formatMediumDate(item.airDateTime);
        (groups[label] ??= []).add(item);
      }
    } else if (DateUtils.isSameDay(_selectedDate, _now)) {
      final upcoming = releases
          .where((item) => item.airDateTime.isAfter(_now))
          .toList();
      if (upcoming.isNotEmpty) {
        final nextTime = upcoming.first.airingAt;
        groups['Next up'] = upcoming
            .where((item) => item.airingAt == nextTime)
            .toList();
        groups['Later today'] = upcoming
            .where((item) => item.airingAt > nextTime)
            .toList();
      }
      groups['Aired'] = releases
          .where((item) => !item.airDateTime.isAfter(_now))
          .toList()
          .reversed
          .toList();
    } else {
      groups[_selectedDate.isBefore(_now) ? 'Aired' : 'Upcoming'] = releases;
    }

    return [
      for (final group in groups.entries)
        if (group.value.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: _sectionHeader(colors, group.key, group.value.length),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverList.builder(
              itemCount: group.value.length,
              itemBuilder: (context, index) => Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: _releaseCard(group.value[index]),
              ),
            ),
          ),
        ],
    ];
  }
}
