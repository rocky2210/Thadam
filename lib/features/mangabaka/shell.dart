import 'package:thadam/core/widgets/design/thadam_confetti.dart';
import 'dart:math' as math;
import 'package:thadam/features/profile/widgets/profile_media_summaries.dart';
import 'package:thadam/features/profile/widgets/profile_statistics.dart';
import 'package:thadam/features/home/widgets/home_layout.dart';
import 'package:thadam/features/editorial/editorial_entry.dart';
import 'package:thadam/features/editorial/editorial_screen.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:thadam/features/activity/activity_layout.dart';
import 'package:thadam/core/motion/app_motion.dart';
import 'package:thadam/features/profile/widgets/profile_layout.dart';
import 'package:thadam/features/profile/widgets/profile_stat_card.dart';
import 'package:thadam/features/home/widgets/interest_stack_card.dart';
import 'package:thadam/features/detail/widgets/detail_header.dart';
import 'package:thadam/features/detail/widgets/entry_editor_sheet.dart';
import 'package:thadam/features/home/widgets/featured_carousel.dart';
import 'package:thadam/features/browse/widgets/browse_list_row.dart';
import 'package:thadam/features/browse/widgets/catalog_filters.dart';
import 'package:thadam/features/list/widgets/media_list_card.dart';
import 'package:thadam/features/list/models/media_list_models.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:thadam/core/widgets/copyable_media_title.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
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
import 'package:thadam/features/settings/screens/settings_hub_screen.dart';
import 'package:thadam/features/profile/widgets/profile_shortcut.dart';
import 'client.dart';
import 'statuses.dart';

part 'catalog.dart';
part 'home.dart';
part 'library.dart';
part 'collections.dart';
part 'stack_actions.dart';
part 'details.dart';
part 'series_feed.dart';
part 'news.dart';
part 'editor.dart';

class MangaBakaShell extends StatefulWidget {
  const MangaBakaShell({super.key});
  @override
  State<MangaBakaShell> createState() => _ShellState();
}

class _ShellState extends State<MangaBakaShell> {
  final settings = SettingsManager();
  final library = _LibraryStore();
  @override
  void dispose() {
    library.dispose();
    super.dispose();
  }

  late AppStartPage page = settings.defaultStartPage == AppStartPage.calendar
      ? AppStartPage.home
      : settings.defaultStartPage;
  late final visited = {page};

  Widget screen(AppStartPage tab) => switch (tab) {
    AppStartPage.home => _Home(library),
    AppStartPage.list => _Catalog(store: library),
    AppStartPage.browse => _Catalog(browseStore: library),
    AppStartPage.profile => _Profile(library),
    AppStartPage.calendar => const SizedBox.shrink(),
  };
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([settings, mangaBaka]),
    builder: (context, _) {
      final floating = settings.floatingNavigation;
      return Scaffold(
        extendBody: floating,
        body: IndexedStack(
          key: ValueKey((
            mangaBaka.generation,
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
          pageOrder: settings.navigationOrder
              .where((p) => p != AppStartPage.calendar)
              .toList(),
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
    label: const Text('Connect MangaBaka'),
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
