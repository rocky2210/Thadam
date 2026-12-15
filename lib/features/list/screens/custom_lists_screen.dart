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
import 'package:thadam/core/widgets/design/thadam_spinner.dart';
import 'package:thadam/features/detail/screens/media_detail_screen.dart';
import 'package:thadam/features/detail/widgets/list_entry_editor.dart';
import 'package:thadam/features/home/models/home_models.dart';
import 'package:thadam/features/list/models/media_list_models.dart';
import 'package:thadam/features/list/services/anime_list_service.dart';
import 'package:thadam/features/list/services/manga_list_service.dart';
import 'package:thadam/features/list/services/media_list_store.dart';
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
  late final _tabs = TabController(length: _statuses.length, vsync: this)
    ..addListener(_statusChanged);
  late bool _isAnime = widget.isAnime;
  String? _listName;
  int _statusIndex = 0;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialCollection;
    if (initial != null && initial.customLists.isNotEmpty) {
      _collections[_isAnime] = initial;
    }
    _refresh();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _statusChanged() {
    if (_statusIndex != _tabs.index) setState(() => _statusIndex = _tabs.index);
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
      _tabs.index = 0;
    });
    if (!_collections.containsKey(isAnime)) _refresh();
  }

  Future<void> _openTitle(MediaListEntry entry) async {
    final revision = _store.revision(widget.viewerId, entry.type);
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => MediaDetailScreen(
          mediaId: entry.mediaId,
          initialItem: MediaItem(
            id: entry.mediaId,
            title: entry.title,
            coverImage: entry.coverImage,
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
  Widget build(BuildContext context) {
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
    final allEntries = selected.entriesForStatus('ALL');
    final counts = {'ALL': allEntries.length};
    for (final entry in allEntries) {
      counts.update(entry.status, (count) => count + 1, ifAbsent: () => 1);
    }
    final status = _statuses[_statusIndex];
    final entries = status == 'ALL'
        ? allEntries
        : allEntries.where((entry) => entry.status == status).toList();
    final loading = _pending.containsKey(_isAnime);
    final failed = _errors.contains(_isAnime);
    final style = _isAnime
        ? settings.resolvedAnimeListStyle
        : settings.resolvedMangaListStyle;
    final columns = _isAnime
        ? settings.resolvedAnimeGridColumnCount
        : settings.resolvedMangaGridColumnCount;

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: colors.background,
        surfaceTintColor: Colors.transparent,
        title: Text(
          'Custom Lists',
          style: AppTypography.display(color: colors.text, fontSize: 20),
        ),
        actions: [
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
            child: ThadamIconToggle(
              first: (LucideIcons.clapperboard, 'Anime'),
              second: (LucideIcons.book_open, 'Manga'),
              firstSelected: _isAnime,
              onChanged: _changeType,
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
                : ThadamRefreshIndicator(
                    onRefresh: _refresh,
                    child: _results(
                      entries,
                      style,
                      columns,
                      emptyMessage: collection == null && failed
                          ? 'Could not load your AniList custom lists.'
                          : groups.isEmpty
                          ? 'No custom ${_isAnime ? 'anime' : 'manga'} lists yet.'
                          : 'No titles match this status.',
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _results(
    List<MediaListEntry> entries,
    AppListStyle style,
    int columns, {
    required String emptyMessage,
  }) {
    const physics = AlwaysScrollableScrollPhysics();
    if (entries.isEmpty) {
      return ListView(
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
      physics: physics,
      padding: const EdgeInsets.fromLTRB(0, 4, 0, 24),
      itemCount: entries.length,
      itemBuilder: (_, index) => card(index),
    );
  }
}
