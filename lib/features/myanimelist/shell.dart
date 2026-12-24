import 'package:thadam/features/detail/widgets/detail_content.dart';
import 'package:thadam/features/detail/models/anime_episode.dart';
import 'services.dart';
import 'package:thadam/features/detail/widgets/statistics_panels.dart';
import 'package:thadam/core/theme/season_palette.dart';
import 'package:thadam/core/widgets/design/thadam_confetti.dart';
import 'package:thadam/core/motion/app_motion.dart';
import 'package:thadam/features/profile/widgets/profile_stat_card.dart';
import 'package:share_plus/share_plus.dart';
import 'package:thadam/features/calendar/models/schedule_models.dart';
import 'package:thadam/features/calendar/widgets/schedule_release_card.dart';
import 'package:thadam/features/home/screens/home_screen.dart'
    show HomeSeasonCards;
import 'package:thadam/features/home/widgets/interest_stacks.dart';
import 'package:thadam/features/profile/widgets/profile_shortcut.dart';
import 'package:thadam/features/activity/activity_layout.dart';
import 'dart:math' as math;
import 'package:thadam/features/profile/widgets/profile_media_summaries.dart';
import 'package:thadam/features/home/widgets/home_layout.dart';
import 'package:thadam/features/editorial/editorial_screen.dart';
import 'package:thadam/features/profile/widgets/profile_layout.dart';
import 'package:thadam/features/detail/widgets/detail_header.dart';
import 'package:thadam/features/detail/widgets/cast_profile.dart';
import 'package:thadam/features/detail/widgets/entry_editor_sheet.dart';
import 'package:thadam/features/home/widgets/featured_carousel.dart';
import 'package:thadam/features/browse/widgets/browse_list_row.dart';
import 'package:thadam/features/browse/widgets/catalog_filters.dart';
import 'package:thadam/features/list/widgets/media_list_card.dart';
import 'package:thadam/features/list/models/media_list_models.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/core/settings/sound_player.dart';
import 'package:thadam/core/settings/settings_enums.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/theme/app_typography.dart';
import 'package:thadam/core/widgets/thadam_snack_bar.dart';
import 'package:thadam/core/widgets/design/thadam_nav.dart';
import 'package:thadam/core/widgets/design/thadam_media_image.dart';
import 'package:thadam/core/widgets/design/thadam_search_field.dart';
import 'package:thadam/core/widgets/design/thadam_icon_toggle.dart';
import 'package:thadam/core/widgets/design/thadam_outline_chip.dart';
import 'package:thadam/core/widgets/design/thadam_refresh_indicator.dart';
import 'package:thadam/core/widgets/design/thadam_spinner.dart';
import 'package:thadam/features/browse/widgets/browse_media_card.dart';
import 'package:thadam/features/home/models/home_models.dart';
import 'package:thadam/features/list/widgets/thadam_list_tab_bar.dart';
import 'package:thadam/features/settings/screens/accounts_settings_screen.dart';
import 'client.dart';
import 'package:thadam/features/list/widgets/list_back_to_top_button.dart';
import 'public_catalog.dart';

part 'catalog.dart';
part 'calendar.dart';
part 'filters.dart';
part 'library.dart';
part 'details.dart';
part 'detail_tabs.dart';
part 'streaming.dart';
part 'profile.dart';
part 'social.dart';

class MyAnimeListShell extends StatefulWidget {
  const MyAnimeListShell({super.key});
  @override
  State<MyAnimeListShell> createState() => _ShellState();
}

class _ShellState extends State<MyAnimeListShell> {
  final settings = SettingsManager();
  late AppStartPage page = settings.defaultStartPage;
  late final visited = {page};
  bool listAnime = true;
  int listRevision = 0;
  void showList(bool anime) {
    setState(() {
      listAnime = anime;
      listRevision++;
      page = AppStartPage.list;
      visited.add(page);
    });
  }

  Widget screen(AppStartPage tab) => switch (tab) {
    AppStartPage.home => const _Home(),
    AppStartPage.list => _Library(
      key: ValueKey(listRevision),
      initialAnime: listAnime,
    ),
    AppStartPage.browse => const _Catalog(),
    AppStartPage.profile => _Profile(showList),
    AppStartPage.calendar => const _Calendar(),
  };
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([settings, malClient]),
    builder: (context, _) {
      final floating = settings.floatingNavigation;
      return Scaffold(
        extendBody: floating,
        body: IndexedStack(
          key: ValueKey((
            malClient.generation,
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
Widget _connect(BuildContext context) => Center(
  child: FilledButton.icon(
    icon: const Icon(LucideIcons.user),
    label: const Text('Connect MyAnimeList'),
    onPressed: () => _open(context, const AccountsSettingsScreen()),
  ),
);
AppBar _bar(
  BuildContext context,
  String title, [
  List<Widget> actions = const [],
]) {
  final colors = context.thadamColors;
  return AppBar(
    backgroundColor: colors.background,
    surfaceTintColor: Colors.transparent,
    iconTheme: IconThemeData(color: colors.textMuted, size: 21),
    actionsIconTheme: IconThemeData(color: colors.textMuted, size: 21),
    title: Text(
      title,
      style: AppTypography.display(
        color: colors.text,
        fontSize: AppTypography.pageTitleSize(colors.minimal),
      ),
    ),
    actions: actions,
  );
}

Widget _heading(BuildContext context, String title) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 12),
  child: Text(
    title,
    style: AppTypography.display(
      color: context.thadamColors.text,
      fontSize: 17,
    ),
  ),
);
Widget _retry(Object? error, VoidCallback retry) => Center(
  child: TextButton.icon(
    icon: const Icon(LucideIcons.refresh_cw),
    onPressed: retry,
    label: Text(problem(error)),
  ),
);
const _padding = EdgeInsets.fromLTRB(16, 12, 16, 110);

class _Load<T> extends StatefulWidget {
  final Future<T> Function() load;
  final Widget Function(T, Future<void> Function()) builder;
  const _Load(this.load, this.builder, {super.key});
  @override
  State<_Load<T>> createState() => _LoadState<T>();
}

class _LoadState<T> extends State<_Load<T>> {
  late Future<T> future = widget.load();
  Future<void> reload() async {
    setState(() {
      future = widget.load();
    });
    try {
      await future;
    } catch (_) {
      /* FutureBuilder displays the failure. */
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
    future: future,
    builder: (context, snapshot) {
      if (snapshot.hasError) return _retry(snapshot.error, reload);
      if (!snapshot.hasData) return const Center(child: ThadamSpinner());
      return widget.builder(snapshot.requireData, reload);
    },
  );
}

String _kind(bool anime) => anime ? 'anime' : 'manga';

MediaItem _item(Json raw, bool anime) {
  final official = raw['mal_id'] == null;
  final titles = object(raw['alternative_titles']);
  final title = switch (SettingsManager().defaultTitleLanguage) {
    TitleLanguage.english => raw['title_english'] ?? titles['en'],
    TitleLanguage.native => raw['title_japanese'] ?? titles['ja'],
    _ => null,
  };
  final image = object(raw['images']?['jpg'] ?? raw['main_picture']);
  final adult = official
      ? raw['nsfw'] == 'black'
      : (raw['rating'] ?? '').toString().startsWith('Rx') ||
            [
              ...rows(raw['genres']),
              ...rows(raw['explicit_genres']),
            ].any((e) => e['mal_id'] == 12 || e['name'] == 'Hentai');
  return MediaItem(
    id: raw['mal_id'] ?? raw['id'],
    type: anime ? 'ANIME' : 'MANGA',
    title: title is String && title.trim().isNotEmpty
        ? title
        : raw['title'] ?? 'Untitled',
    coverImage:
        image['large_image_url'] ??
        image['image_url'] ??
        image['large'] ??
        image['medium'] ??
        '',
    format: raw['type'] ?? raw['media_type'],
    status: raw['status'],
    episodes: raw['episodes'] ?? raw['num_episodes'],
    chapters: raw['chapters'] ?? raw['num_chapters'],
    averageScore: raw['score'] == null
        ? null
        : (raw['score'] as num).toDouble() * 10,
    isAdult: adult,
  );
}

List<MediaItem> _items(Json response, bool anime) => rows(response['data'])
    .where((r) => r['mal_id'] is int)
    .map((r) => _item(r, anime))
    .where((i) => SettingsManager().allowsMedia(i.isAdult))
    .toList();
void _details(BuildContext context, MediaItem item) =>
    _open(context, _Details(item));
Widget _typeToggle(bool anime, ValueChanged<bool> change) => ThadamIconToggle(
  first: (LucideIcons.tv, 'Anime'),
  second: (LucideIcons.book_open, 'Manga'),
  firstSelected: anime,
  onChanged: change,
);
Widget _styleToggle(bool grid, ValueChanged<bool> change) => ThadamIconToggle(
  first: (LucideIcons.layout_grid, 'Grid view'),
  second: (LucideIcons.list, 'List view'),
  firstSelected: grid,
  onChanged: change,
);
void _toast(BuildContext context, String message) => ScaffoldMessenger.of(
  context,
).showSnackBar(ThadamSnackBar(content: Text(message)));
