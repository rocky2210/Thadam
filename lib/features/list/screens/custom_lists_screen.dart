import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:thadam/core/di/service_locator.dart';
import 'package:thadam/core/network/anilist_client.dart';
import 'package:thadam/core/settings/settings_enums.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/core/theme/app_typography.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/widgets/design/thadam_icon_toggle.dart';
import 'package:thadam/core/widgets/design/thadam_outline_chip.dart';
import 'package:thadam/core/widgets/design/thadam_refresh_indicator.dart';
import 'package:thadam/core/widgets/design/thadam_search_field.dart';
import 'package:thadam/core/widgets/design/thadam_spinner.dart';
import 'package:thadam/features/detail/screens/media_detail_screen.dart';
import 'package:thadam/features/detail/widgets/list_entry_editor.dart';
import 'package:thadam/features/home/models/home_models.dart';
import 'package:thadam/features/list/models/media_list_models.dart';
import 'package:thadam/features/list/services/anime_list_service.dart';
import 'package:thadam/features/list/services/manga_list_service.dart';
import 'package:thadam/features/list/services/media_list_store.dart';
import 'package:thadam/features/list/widgets/list_back_to_top_button.dart';
import 'package:thadam/features/list/widgets/media_list_card.dart';
import 'package:thadam/features/list/widgets/thadam_list_tab_bar.dart';

class CustomListsScreen extends StatefulWidget {
  const CustomListsScreen({
    super.key,
    required this.viewerId,
    required this.isAnime,
    this.initialCollection,
  });

  final int viewerId;
  final bool isAnime;
  final MediaListCollection? initialCollection;

  @override
  State<CustomListsScreen> createState() => _CustomListsScreenState();
}

class _CustomListsScreenState extends State<CustomListsScreen>
    with SingleTickerProviderStateMixin {
  static const _statuses = [
    'ALL',
    'CURRENT',
    'PLANNING',
    'COMPLETED',
    'PAUSED',
    'DROPPED',
    'REPEATING',
  ];

  final _client = getIt<AnilistClient>();
  final _store = getIt<MediaListStore>();
  final _collections = <bool, MediaListCollection>{};
  final _pending = <bool, Future<void>>{};
  final _errors = <bool>{};
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();
  int get _defaultTabIndex {
    final settings = SettingsManager();
    final status = _isAnime
        ? settings.animeDefaultTab
        : settings.mangaDefaultTab;
    return _statuses.indexOf(status).clamp(0, _statuses.length - 1);
  }

  late final _tabs = TabController(
    length: _statuses.length,
    vsync: this,
    initialIndex: _defaultTabIndex,
  );
  final _scrollControllers = <String, ScrollController>{};
  bool _showScrollToTop = false;

  ScrollController get _activeScroll =>
      _scrollControllers[_statuses[_tabs.index]]!;

  void _updateScrollButton() {
    if (!mounted) return;
    final controller = _activeScroll;
    final visible = controller.positions.length == 1 && controller.offset > 240;
    if (visible != _showScrollToTop) {
      setState(() => _showScrollToTop = visible);
    }
  }

  void _scrollToTop() {
    final controller = _activeScroll;
    if (controller.positions.length != 1) return;
    controller.animateTo(
      0,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  late bool _isAnime = widget.isAnime;
  String? _listName;
  bool _searchOpen = false;
  bool? _gridView;

  @override
  void initState() {
    super.initState();
    for (final status in _statuses) {
      _scrollControllers[status] = ScrollController(
        // Restoring a collection's saved offset does not emit a scroll event.
        onAttach: (_) => WidgetsBinding.instance.addPostFrameCallback(
          (_) => _updateScrollButton(),
        ),
      )..addListener(_updateScrollButton);
    }
    _tabs.addListener(_updateScrollButton);
    final initial = widget.initialCollection;
    if (initial != null && initial.customLists.isNotEmpty) {
      _collections[_isAnime] = initial;
    }
    _refresh();
  }

  @override
  void dispose() {
    _tabs.dispose();
    for (final controller in _scrollControllers.values) {
      controller.dispose();
    }
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _toggleSearch() {
    if (_searchOpen) {
      _searchFocus.unfocus();
      _searchController.clear();
      setState(() => _searchOpen = false);
      return;
    }
    setState(() => _searchOpen = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _searchOpen) _searchFocus.requestFocus();
    });
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() {});
  }

  Future<void> _refresh() {
    final isAnime = _isAnime;
    if (_pending[isAnime] case final pending?) return pending;
    final request = _load(isAnime).whenComplete(() {
      _pending.remove(isAnime);
      if (mounted) setState(() {});
    });
    setState(() {
      _errors.remove(isAnime);
      _pending[isAnime] = request;
    });
    return request;
  }

  Future<void> _load(bool isAnime, {bool retryAfterEdit = true}) async {
    final type = isAnime ? 'ANIME' : 'MANGA';
    bool isCurrent() => mounted && _client.viewerId == widget.viewerId;
    try {
      if (_collections[isAnime] == null) {
        final cached = await _store.read(widget.viewerId, type);
        if (!isCurrent()) return;
        if (cached != null && cached.collection.customLists.isNotEmpty) {
          setState(() => _collections[isAnime] = cached.collection);
        }
      }
      if (!isCurrent()) return;
      final revision = _store.revision(widget.viewerId, type);
      final snapshot = isAnime
          ? await getIt<AnimeListService>().fetchAnimeList(widget.viewerId)
          : await getIt<MangaListService>().fetchMangaList(widget.viewerId);
      if (!isCurrent()) return;
      if (_store.revision(widget.viewerId, type) != revision) {
        if (retryAfterEdit) await _load(isAnime, retryAfterEdit: false);
        return;
      }
      final collection = MediaListCollection.fromJson(snapshot);
      setState(() {
        _collections[isAnime] = collection;
        if (_isAnime == isAnime &&
            !collection.customLists.any((group) => group.name == _listName)) {
          _listName = null;
        }
      });
      await _store.save(
        widget.viewerId,
        type,
        snapshot,
        revisionAtFetch: revision,
        refreshedAt: DateTime.now(),
      );
    } catch (_) {
      if (isCurrent()) setState(() => _errors.add(isAnime));
    }
  }

  void _changeType(bool isAnime) {
    if (isAnime == _isAnime) return;
    setState(() {
      _isAnime = isAnime;
      _listName = null;
      _tabs.index = _defaultTabIndex;
    });
    if (!_collections.containsKey(isAnime)) _refresh();
  }

  Future<void> _openTitle(MediaListEntry entry) async {
    _searchFocus.unfocus();
    final revision = _store.revision(widget.viewerId, entry.type);
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => MediaDetailScreen(
          mediaId: entry.mediaId,
          initialItem: MediaItem(
            id: entry.mediaId,
            title: entry.title,
            coverImage: entry.coverImage,
            isAdult: entry.isAdult,
            bannerImage: entry.bannerImage,
            type: entry.type,
            status: entry.mediaStatus,
            episodes: entry.episodes,
            chapters: entry.chapters,
          ),
          initialProgress: (
            viewerId: widget.viewerId,
            status: entry.status,
            progress: entry.progress,
            volumes: entry.progressVolumes,
          ),
        ),
      ),
    );
    if (mounted &&
        _client.viewerId == widget.viewerId &&
        _store.revision(widget.viewerId, entry.type) != revision) {
      await _refresh();
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: SettingsManager(),
    builder: (context, _) => _buildScreen(context),
  );

  Widget _buildScreen(BuildContext context) {
    final colors = context.thadamColors;
    final settings = SettingsManager();
    final collection = _collections[_isAnime];
    final groups = collection?.customLists ?? const [];
    final selected = MediaListCollection(
      lists: [
        for (final group in groups)
          if (_listName == null || group.name == _listName) group,
      ],
    );
    final query = _searchController.text.trim().toLowerCase();
    final counts = <String, int>{'ALL': 0};
    final visible = <String, List<MediaListEntry>>{'ALL': []};
    final allEntries = selected
        .entriesForStatus('ALL')
        .where((entry) => settings.allowsMedia(entry.isAdult));
    for (final entry in allEntries) {
      final status = entry.status.toUpperCase();
      counts['ALL'] = counts['ALL']! + 1;
      if (status != 'ALL') {
        counts.update(status, (count) => count + 1, ifAbsent: () => 1);
      }
      if (query.isEmpty || entry.title.toLowerCase().contains(query)) {
        visible['ALL']!.add(entry);
        if (status != 'ALL') (visible[status] ??= []).add(entry);
      }
    }
    final loading = _pending.containsKey(_isAnime);
    final failed = _errors.contains(_isAnime);
    final preferredStyle = _isAnime
        ? settings.resolvedAnimeListStyle
        : settings.resolvedMangaListStyle;
    final grid = _gridView ?? preferredStyle.isGrid;
    final style = grid == preferredStyle.isGrid
        ? preferredStyle
        : (grid ? AppListStyle.compactGrid : AppListStyle.compact);
    final columns = _isAnime
        ? settings.resolvedAnimeGridColumnCount
        : settings.resolvedMangaGridColumnCount;
    final searchHeight =
        50.0 +
        (MediaQuery.textScalerOf(context).scale(14) - 14).clamp(0.0, 30.0);

    Widget statusPage(String status) => ThadamRefreshIndicator(
      key: PageStorageKey((_isAnime, _listName, status)),
      onRefresh: _refresh,
      child: _results(
        _scrollControllers[status]!,
        visible[status] ?? const [],
        style,
        columns,
        emptyMessage: collection == null && failed
            ? 'Could not load your AniList custom lists.'
            : groups.isEmpty
            ? 'No custom ${_isAnime ? 'anime' : 'manga'} lists yet.'
            : query.isNotEmpty
            ? 'No titles match your search.'
            : 'No titles match this status.',
      ),
    );

    return Scaffold(
      backgroundColor: colors.background,
      floatingActionButton: ListBackToTopButton(
        visible: groups.isNotEmpty && _showScrollToTop,
        onPressed: _scrollToTop,
        heroTag: 'custom-lists-scroll-top',
      ),
      appBar: AppBar(
        backgroundColor: colors.background,
        surfaceTintColor: Colors.transparent,
        title: Text(
          'Custom Lists',
          style: AppTypography.display(color: colors.text, fontSize: 20),
        ),
        actions: [
          IconButton(
            tooltip: _searchOpen ? 'Close search' : 'Search custom lists',
            icon: Icon(
              _searchOpen ? LucideIcons.x : LucideIcons.search,
              size: 19,
              color: colors.textMuted,
            ),
            onPressed: _toggleSearch,
          ),
          IconButton(
            tooltip: 'Refresh custom lists',
            icon: const Icon(LucideIcons.refresh_cw, size: 19),
            onPressed: loading ? null : _refresh,
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                ThadamIconToggle(
                  first: (LucideIcons.layout_grid, 'Grid view'),
                  second: (LucideIcons.list, 'List view'),
                  firstSelected: grid,
                  onChanged: (value) => setState(() => _gridView = value),
                ),
                ThadamIconToggle(
                  first: (LucideIcons.clapperboard, 'Anime'),
                  second: (LucideIcons.book_open, 'Manga'),
                  firstSelected: _isAnime,
                  onChanged: _changeType,
                ),
              ],
            ),
          ),
          if (_searchOpen)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: SizedBox(
                height: searchHeight,
                child: ThadamSearchField(
                  hint: _isAnime
                      ? 'Search your anime...'
                      : 'Search your manga...',
                  controller: _searchController,
                  focusNode: _searchFocus,
                  onChanged: (_) => setState(() {}),
                  onClear: _searchController.text.isEmpty ? null : _clearSearch,
                ),
              ),
            ),
          if (groups.isNotEmpty) ...[
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Row(
                children: [
                  ThadamOutlineChip(
                    label: 'All lists',
                    icon: LucideIcons.list,
                    selected: _listName == null,
                    compact: true,
                    onTap: () => setState(() => _listName = null),
                  ),
                  for (final group in groups)
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: ThadamOutlineChip(
                        label: group.name,
                        compact: true,
                        selected: _listName == group.name,
                        onTap: () => setState(() => _listName = group.name),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 16, bottom: 8),
              child: ThadamListTabBar(
                controller: _tabs,
                statuses: _statuses,
                counts: counts,
                statusLabels: {
                  'ALL': 'All',
                  for (final status in _statuses.skip(1))
                    status: listEntryStatusLabel(status, _isAnime),
                },
              ),
            ),
          ],
          if (failed && collection != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Text(
                'Could not refresh. Showing your last saved lists.',
                style: AppTypography.sans(
                  color: colors.textMuted,
                  fontSize: 12,
                ),
              ),
            ),
          Expanded(
            child: collection == null && loading
                ? const Center(child: ThadamSpinner())
                : groups.isEmpty
                ? statusPage('ALL')
                : TabBarView(
                    controller: _tabs,
                    physics: const PageScrollPhysics(),
                    children: _statuses.map(statusPage).toList(),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _results(
    ScrollController controller,
    List<MediaListEntry> entries,
    AppListStyle style,
    int columns, {
    required String emptyMessage,
  }) {
    const physics = AlwaysScrollableScrollPhysics();
    if (entries.isEmpty) {
      return ListView(
        controller: controller,
        physics: physics,
        padding: const EdgeInsets.all(24),
        children: [
          Center(child: Text(emptyMessage, textAlign: TextAlign.center)),
        ],
      );
    }
    Widget card(int index) {
      final entry = entries[index];
      return MediaListCard(
        key: ValueKey(entry.id),
        entry: entry,
        style: style,
        onTap: () => _openTitle(entry),
      );
    }

    if (style.isGrid) {
      return GridView.builder(
        controller: controller,
        physics: physics,
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns > 0 ? columns : 3,
          crossAxisSpacing: 8,
          mainAxisSpacing: 12,
          childAspectRatio: style == AppListStyle.coverOnlyGrid ? .68 : .52,
        ),
        itemCount: entries.length,
        itemBuilder: (_, index) => card(index),
      );
    }
    return ListView.builder(
      controller: controller,
      physics: physics,
      padding: const EdgeInsets.fromLTRB(0, 4, 0, 24),
      itemCount: entries.length,
      itemBuilder: (_, index) => card(index),
    );
  }
}
