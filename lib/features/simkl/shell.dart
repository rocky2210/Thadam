import 'package:thadam/core/widgets/copyable_media_title.dart';
import 'package:thadam/core/motion/app_motion.dart';
import 'package:thadam/features/home/widgets/home_layout.dart';
import 'package:thadam/features/profile/widgets/profile_layout.dart';
import 'package:thadam/features/detail/widgets/detail_header.dart';
import 'package:thadam/features/detail/widgets/entry_editor_sheet.dart';
import 'package:thadam/features/home/widgets/featured_carousel.dart';
import 'package:thadam/features/browse/widgets/browse_list_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/core/settings/sound_player.dart';
import 'package:thadam/core/settings/settings_enums.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/theme/app_typography.dart';
import 'package:thadam/core/widgets/design/thadam_nav.dart';
import 'package:thadam/core/widgets/design/thadam_search_field.dart';
import 'package:thadam/core/widgets/design/thadam_icon_toggle.dart';
import 'package:thadam/core/widgets/design/thadam_refresh_indicator.dart';
import 'package:thadam/core/widgets/design/thadam_spinner.dart';
import 'package:thadam/features/browse/widgets/browse_media_card.dart';
import 'package:thadam/features/home/models/home_models.dart';
import 'package:thadam/features/list/widgets/thadam_list_tab_bar.dart';
import 'package:thadam/features/settings/screens/accounts_settings_screen.dart';
import 'package:thadam/features/list/widgets/list_back_to_top_button.dart';
import 'dart:async';
import 'client.dart';

import 'package:share_plus/share_plus.dart';
import 'package:thadam/features/calendar/models/schedule_models.dart';
import 'package:thadam/features/calendar/widgets/schedule_release_card.dart';
import 'package:thadam/features/detail/widgets/detail_content.dart';
import 'package:thadam/features/detail/models/anime_episode.dart';
import 'package:thadam/features/list/models/media_list_models.dart';
import 'package:thadam/features/list/widgets/media_list_card.dart';
import 'package:thadam/features/profile/widgets/profile_media_summaries.dart';
import 'package:thadam/features/profile/widgets/profile_statistics.dart';
import 'package:thadam/features/browse/widgets/catalog_filters.dart';
import 'package:thadam/core/widgets/design/thadam_outline_chip.dart';
import 'package:thadam/features/detail/widgets/statistics_panels.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'metadata.dart';
part 'extra_tabs.dart';
part 'calendar.dart';
part 'filters.dart';
part 'catalog.dart';
part 'details.dart';
part 'editor.dart';

class SimklShell extends StatefulWidget {
  const SimklShell({super.key});
  @override
  State<SimklShell> createState() => _ShellState();
}

class _ShellState extends State<SimklShell> {
  final settings = SettingsManager();
  late AppStartPage page = settings.defaultStartPage;
  late final visited = {page};

  late Kind kind = Kind.values.byName(settings.simklStart);
  late Kind listKind = settings.simklListStart == 'default'
      ? kind
      : Kind.values.byName(settings.simklListStart);
  late String start = settings.simklStart;
  late String listStart = settings.simklListStart;
  void choose(Kind value) {
    kind = value;
    if (settings.simklListStart == 'default') listKind = value;
  }

  bool failed = false;
  @override
  void initState() {
    super.initState();
    simkl.addListener(accountChanged);
    accountChanged();
  }

  int? current;
  void accountChanged() {
    if (current == simkl.generation) return;
    current = simkl.generation;
    failed = false;
    if (simkl.connected) unawaited(refresh());
  }

  Future<void> refresh() async {
    final epoch = current;
    try {
      if (simkl.name == null) await simkl.profile();
      await simkl.sync(refresh: true);
      if (mounted && current == epoch) setState(() => failed = false);
    } catch (_) {
      if (mounted && current == epoch) setState(() => failed = true);
    }
  }

  @override
  void dispose() {
    simkl.removeListener(accountChanged);
    super.dispose();
  }

  void go(AppStartPage p) => setState(() {
    page = p;
    visited.add(p);
  });
  Widget _statusBar(Kind kind, List<Entry> entries) {
    final c = context.thadamColors;
    final parts = {
      for (final s in kind.statuses)
        s: entries.where((e) => e.status == s).length,
    }..removeWhere((_, v) => v == 0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: SizedBox(
            height: 8,
            child: parts.isEmpty
                ? ColoredBox(color: c.surfaceRaised)
                : Row(
                    children: [
                      for (final p in parts.entries)
                        Expanded(
                          flex: p.value,
                          child: ColoredBox(
                            color: c.forStatus(statusKeys[p.key]!),
                            child: const SizedBox.expand(),
                          ),
                        ),
                    ],
                  ),
          ),
        ),
        if (parts.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Wrap(
              spacing: 12,
              runSpacing: 6,
              children: [
                for (final p in parts.entries)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.circle,
                        size: 8,
                        color: c.forStatus(statusKeys[p.key]!),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${statusLabels[p.key]} ${p.value}',
                        style: AppTypography.sans(
                          color: c.textMuted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _summary(Kind k) {
    final list = simkl
        .entries(k)
        .where((e) => SettingsManager().allowsMedia(e.title.media.isAdult))
        .toList();
    final rated = list.where((e) => e.rating > 0).toList();
    final done = list.where((e) => e.status == 'completed').length;
    final watching = list.where((e) => e.status == 'watching').length;
    final planned = list.where((e) => e.status == 'plantowatch').length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: InkWell(
        onTap: () {
          listKind = k;
          go(AppStartPage.list);
        },
        child: ProfileMediaSummaryCard(
          title: k.label,
          icon: _icons[k]!,
          count: list.length,
          mean: rated.isEmpty
              ? null
              : 10 * rated.fold<int>(0, (n, e) => n + e.rating) / rated.length,
          scoreFallback: _statusBar(k, list),
          metrics: [
            ('Completed', '$done'),
            ('Planned', '$planned'),
            if (k == Kind.movies)
              ('Rated', '${rated.length}')
            else
              ('Watching', '$watching'),
          ],
        ),
      ),
    );
  }

  Widget _statistics(Kind kind) {
    final stats = LibraryStatistics();
    for (final entry in simkl.entries(kind)) {
      final title = entry.title;
      if (!SettingsManager().allowsMedia(title.media.isAdult)) continue;
      stats.add(
        status: entry.status,
        group: kind == Kind.anime
            ? title.media.format ?? 'Anime'
            : title.year.isEmpty
            ? 'Unknown'
            : title.year,
        score: entry.rating,
        progress: kind == Kind.movies
            ? (entry.status == 'completed' ? 1 : 0)
            : entry.count,
      );
    }
    return LibraryBreakdown(
      key: PageStorageKey(kind),
      data: stats,
      icon: _icons[kind]!,
      movies: kind == Kind.movies,
      labels: {for (final key in kind.statuses) key: statusLabels[key]!},
      colorKeys: statusKeys,
      groupTitle: kind == Kind.anime ? 'Formats' : 'Release years',
    );
  }

  Widget screen(AppStartPage tab) {
    if (tab == AppStartPage.profile) {
      return ProfileLayout(
        provider: AppServiceProvider.simkl,
        connected: simkl.connected,
        loading: simkl.connected && !simkl.loaded && !failed,
        onRefresh: () async {
          if (!simkl.connected) return;
          try {
            await simkl.profile();
          } catch (_) {
            if (mounted) setState(() => failed = true);
            return;
          }
          await refresh();
        },
        children: [
          if (simkl.connected) ...[
            ProfileIdentity(
              provider: 'Simkl',
              name: simkl.name ?? 'Simkl',
              avatarUrl: simkl.avatar,
            ),
            if (failed) _retry(refresh),
            for (final k in Kind.values) _summary(k),
            if (simkl.loaded)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
                child: ProfileStatisticsLink(
                  label: 'Movies, TV series & Anime',
                  pages: () => {
                    for (final k in Kind.values) k.label: _statistics(k),
                  },
                ),
              ),
          ],
        ],
      );
    }
    if (tab == AppStartPage.calendar) {
      return _Calendar(
        key: ValueKey(kind),
        kind: kind,
        choose: (k) => setState(() => choose(k)),
      );
    }
    final library = tab == AppStartPage.list;
    final selected = library ? listKind : kind;
    return _Catalog(
      key: ValueKey((
        selected,
        tab,
        library
            ? (
                settings.resolvedAnimeListStyle,
                settings.simklTab(selected.name),
              )
            : null,
        tab == AppStartPage.browse ? settings.resolvedBrowseListStyle : null,
      )),
      kind: selected,
      tab: tab,
      failed: failed,
      refresh: refresh,
      choose: (k) => setState(() {
        if (library) {
          listKind = k;
        } else {
          choose(k);
        }
      }),
      browse: () => go(AppStartPage.browse),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([settings, simkl]),
    builder: (context, _) {
      if (start != settings.simklStart) {
        start = settings.simklStart;
        choose(Kind.values.byName(start));
      }
      if (listStart != settings.simklListStart) {
        listStart = settings.simklListStart;
        listKind = listStart == 'default'
            ? kind
            : Kind.values.byName(listStart);
      }
      final floating = settings.floatingNavigation;
      return Scaffold(
        extendBody: floating,
        body: IndexedStack(
          key: ValueKey((
            simkl.generation,
            settings.showAdultContent,
            settings.defaultTitleLanguage,
          )),
          index: page.index,
          children: [
            for (final tab in AppStartPage.values)
              if (visited.contains(tab))
                TickerMode(enabled: tab == page, child: screen(tab))
              else
                const SizedBox.shrink(),
          ],
        ),
        bottomNavigationBar: ThadamBottomNav(
          selectedPage: page,
          pageOrder: settings.navigationOrder,
          floating: floating,
          onDestinationSelected: (p) => setState(() {
            page = p;
            visited.add(p);
          }),
        ),
      );
    },
  );
}

Future<void> _open(BuildContext context, Widget page) =>
    Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => page));
