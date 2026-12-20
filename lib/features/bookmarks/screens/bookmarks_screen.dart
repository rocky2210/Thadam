import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:thadam/core/di/service_locator.dart';
import 'package:thadam/core/network/anilist_client.dart';
import 'package:thadam/core/motion/app_motion.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/core/theme/app_typography.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/widgets/design/thadam_icon_toggle.dart';
import 'package:thadam/core/widgets/design/thadam_media_image.dart';
import 'package:thadam/core/widgets/design/thadam_refresh_indicator.dart';
import 'package:thadam/core/widgets/design/thadam_search_field.dart';
import 'package:thadam/core/widgets/design/thadam_spinner.dart';
import 'package:thadam/features/auth/services/auth_service.dart';
import 'package:thadam/features/detail/screens/media_detail_screen.dart';
import 'package:thadam/features/detail/widgets/list_entry_editor.dart';
import 'package:thadam/features/list/services/media_list_store.dart';
import 'package:thadam/features/settings/widgets/settings_tile.dart';

import '../models/bookmark.dart';
import '../services/bookmark_store.dart';

class BookmarksScreen extends StatefulWidget {
  const BookmarksScreen({super.key});

  @override
  State<BookmarksScreen> createState() => _BookmarksScreenState();
}

class _BookmarksScreenState extends State<BookmarksScreen> {
  final _store = getIt<BookmarkStore>();
  final _client = getIt<AnilistClient>();
  final _auth = getIt<AuthService>();
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  final _scroll = ScrollController();
  final _statuses = <(String, int), String?>{};
  final _adultFlags = <int, bool>{};
  List<Bookmark> _bookmarks = [];
  bool _anime = true;
  bool _cardView = false;
  bool _searchOpen = false;
  bool _loading = true;
  bool _failed = false;
  int _localRequest = 0;
  int _statusRequest = 0;
  late int? _viewer = _client.viewerId;

  String get _type => _anime ? 'ANIME' : 'MANGA';

  @override
  void initState() {
    super.initState();
    _store.addListener(_bookmarksChanged);
    _auth.addListener(_accountChanged);
    unawaited(_refresh());
  }

  @override
  void dispose() {
    _store.removeListener(_bookmarksChanged);
    _auth.removeListener(_accountChanged);
    _search.dispose();
    _searchFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _accountChanged() {
    if (_viewer == _client.viewerId) return;
    setState(() {
      _viewer = _client.viewerId;
      _statuses.clear();
    });
    unawaited(_refreshStatuses());
  }

  void _bookmarksChanged() => unawaited(_refresh());

  Future<void> _refresh() async {
    final request = ++_localRequest;
    try {
      final stored = await _store.readAll();
      if (!mounted || request != _localRequest) return;
      setState(() {
        _bookmarks = stored;
        _loading = false;
        _failed = false;
      });
      await _refreshStatuses();
    } catch (_) {
      if (!mounted || request != _localRequest) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  Future<void> _refreshStatuses() async {
    final request = ++_statusRequest;
    final viewerId = _client.viewerId;
    final type = _type;
    final missingAdultFlags = {
      for (final bookmark in _bookmarks)
        if (bookmark.media.type == type && bookmark.media.isAdult == null)
          bookmark.media.id,
    };
    final ids = [
      for (final bookmark in _bookmarks)
        if (bookmark.media.type == type &&
            (viewerId != null || _isAdult(bookmark) == null))
          bookmark.media.id,
    ];
    if (ids.isEmpty) return;
    bool isCurrent() =>
        mounted && request == _statusRequest && _client.viewerId == viewerId;

    final cached = viewerId == null
        ? null
        : await getIt<MediaListStore>().read(viewerId, type);
    if (!isCurrent()) return;
    if (cached != null) {
      final idSet = ids.toSet();
      setState(() {
        for (final entry in cached.collection.entriesForStatus('ALL')) {
          if (idSet.contains(entry.mediaId)) {
            _statuses.putIfAbsent((type, entry.mediaId), () => entry.status);
            if (entry.isAdult case final flag?) {
              _adultFlags.putIfAbsent(entry.mediaId, () => flag);
            }
          }
        }
      });
    }

    try {
      const batchSize = 50;
      for (var start = 0; start < ids.length; start += batchSize) {
        final batch = ids.skip(start).take(batchSize).toList();
        final data = await _client.query(
          r'''query BookmarkListStatus($ids: [Int], $type: MediaType!, $signedIn: Boolean!) {
            Page(page: 1, perPage: 50) {
              media(id_in: $ids, type: $type) {
                id isAdult
                mediaListEntry @include(if: $signedIn) { status }
              }
            }
          }''',
          variables: {'ids': batch, 'type': type, 'signedIn': viewerId != null},
        );
        if (!isCurrent()) return;
        final media = data['Page']?['media'] as List?;
        if (media == null) return;
        final resolvedFlags = <int, bool>{};
        setState(() {
          for (final item in media.whereType<Map<String, dynamic>>()) {
            if (item['id'] case final int id) {
              if (item['isAdult'] case final bool flag) {
                _adultFlags[id] = flag;
                if (missingAdultFlags.contains(id)) resolvedFlags[id] = flag;
              }
              _statuses[(type, id)] =
                  item['mediaListEntry']?['status'] as String?;
            }
          }
        });
        await _store.fillMissingAdultFlags(type, resolvedFlags);
        if (!isCurrent()) return;
      }
    } on Exception {
      // Local bookmarks and the viewer's cached statuses remain available.
    }
  }

  Future<void> _open(Bookmark bookmark) async {
    _searchFocus.unfocus();
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => MediaDetailScreen(
          mediaId: bookmark.media.id,
          initialItem: bookmark.media,
        ),
      ),
    );
    if (mounted) unawaited(_refreshStatuses());
  }

  void _toggleSearch() {
    if (_searchOpen) {
      _searchFocus.unfocus();
      setState(() {
        _search.clear();
        _searchOpen = false;
      });
      _scrollToTop();
      return;
    }
    setState(() => _searchOpen = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _searchOpen) _searchFocus.requestFocus();
    });
  }

  void _scrollToTop() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: SettingsManager(),
    builder: (context, _) => _buildScreen(context),
  );

  Widget _buildScreen(BuildContext context) {
    final colors = context.thadamColors;
    final settings = SettingsManager();
    final query = _search.text.trim().toLowerCase();
    final visible = _bookmarks
        .where(
          (bookmark) =>
              bookmark.media.type == _type &&
              settings.allowsMedia(_isAdult(bookmark)) &&
              bookmark.media.title.toLowerCase().contains(query),
        )
        .toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bookmarks'),
        actions: [
          IconButton(
            tooltip: _searchOpen ? 'Close search' : 'Search bookmarks',
            icon: Icon(_searchOpen ? LucideIcons.x : LucideIcons.search),
            onPressed: _toggleSearch,
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                ThadamIconToggle(
                  first: (LucideIcons.layout_grid, 'Card view'),
                  second: (LucideIcons.list, 'List view'),
                  firstSelected: _cardView,
                  onChanged: (cards) {
                    if (cards == _cardView) return;
                    setState(() => _cardView = cards);
                    _scrollToTop();
                  },
                ),
                ThadamIconToggle(
                  first: (LucideIcons.clapperboard, 'Anime'),
                  second: (LucideIcons.book_open, 'Manga'),
                  firstSelected: _anime,
                  onChanged: (anime) {
                    if (anime == _anime) return;
                    setState(() => _anime = anime);
                    _scrollToTop();
                    unawaited(_refreshStatuses());
                  },
                ),
              ],
            ),
          ),
          if (_searchOpen)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: ThadamSearchField(
                hint: _anime
                    ? 'Search anime bookmarks'
                    : 'Search manga bookmarks',
                controller: _search,
                focusNode: _searchFocus,
                onChanged: (_) {
                  setState(() {});
                  _scrollToTop();
                },
                onClear: _search.text.isEmpty
                    ? null
                    : () {
                        setState(_search.clear);
                        _scrollToTop();
                      },
              ),
            ),
          Expanded(
            child: _loading
                ? const Center(child: ThadamSpinner())
                : ThadamRefreshIndicator(
                    onRefresh: _refresh,
                    child: CustomScrollView(
                      controller: _scroll,
                      physics: const AlwaysScrollableScrollPhysics(),
                      slivers: [
                        if (_failed)
                          const SliverToBoxAdapter(
                            child: Padding(
                              padding: EdgeInsets.all(24),
                              child: Center(
                                child: Text(
                                  'Could not load bookmarks. Pull to retry.',
                                ),
                              ),
                            ),
                          ),
                        if (visible.isEmpty && !_failed)
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Center(
                                child: Text(
                                  query.isNotEmpty
                                      ? 'No bookmarks match your search.'
                                      : _anime
                                      ? 'No anime bookmarked yet.'
                                      : 'No manga bookmarked yet.',
                                ),
                              ),
                            ),
                          )
                        else if (_cardView)
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                            sliver: SliverGrid.builder(
                              gridDelegate:
                                  SliverGridDelegateWithMaxCrossAxisExtent(
                                    maxCrossAxisExtent: 165,
                                    mainAxisExtent:
                                        164 +
                                        MediaQuery.textScalerOf(
                                          context,
                                        ).scale(52),
                                    mainAxisSpacing: 12,
                                    crossAxisSpacing: 10,
                                  ),
                              itemCount: visible.length,
                              itemBuilder: (context, index) {
                                final bookmark = visible[index];
                                return _BookmarkCard(
                                  key: ValueKey((
                                    bookmark.media.type,
                                    bookmark.media.id,
                                  )),
                                  bookmark: bookmark,
                                  isAdult: _isAdult(bookmark),
                                  statusLabel: _statusLabel(bookmark),
                                  onTap: () => _open(bookmark),
                                );
                              },
                            ),
                          )
                        else
                          SliverPadding(
                            padding: const EdgeInsets.only(bottom: 24),
                            sliver: SliverList.builder(
                              itemCount: visible.length,
                              itemBuilder: (context, index) {
                                final bookmark = visible[index];
                                return SettingsTile(
                                  key: ValueKey((
                                    bookmark.media.type,
                                    bookmark.media.id,
                                  )),
                                  leading: SizedBox(
                                    width: 46,
                                    height: 66,
                                    child: _BookmarkCover(
                                      bookmark: bookmark,
                                      isAdult: _isAdult(bookmark),
                                    ),
                                  ),
                                  title: bookmark.media.title,
                                  subtitle: _statusLabel(bookmark),
                                  trailing: Icon(
                                    LucideIcons.chevron_right,
                                    size: 17,
                                    color: colors.textMuted,
                                  ),
                                  onTap: () => _open(bookmark),
                                );
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  String? _statusLabel(Bookmark bookmark) {
    final status = _statuses[(_type, bookmark.media.id)];
    return status == null ? null : listEntryStatusLabel(status, _anime);
  }

  bool? _isAdult(Bookmark bookmark) =>
      _adultFlags[bookmark.media.id] ?? bookmark.media.isAdult;
}

class _BookmarkCard extends StatelessWidget {
  const _BookmarkCard({
    super.key,
    required this.bookmark,
    required this.isAdult,
    required this.statusLabel,
    required this.onTap,
  });

  final Bookmark bookmark;
  final bool? isAdult;
  final String? statusLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    return ThadamTappable(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _BookmarkCover(bookmark: bookmark, isAdult: isAdult),
          ),
          const SizedBox(height: 6),
          Text(
            bookmark.media.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.sans(color: colors.text, fontSize: 13),
          ),
          if (statusLabel != null)
            Text(
              statusLabel!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.sans(color: colors.textMuted, fontSize: 11),
            ),
        ],
      ),
    );
  }
}

class _BookmarkCover extends StatelessWidget {
  const _BookmarkCover({required this.bookmark, required this.isAdult});

  final Bookmark bookmark;
  final bool? isAdult;

  @override
  Widget build(BuildContext context) {
    final media = bookmark.media;
    final colors = context.thadamColors;
    final placeholder = ColoredBox(
      color: colors.surfaceRaised,
      child: Icon(LucideIcons.image_off, color: colors.textMuted, size: 18),
    );
    final image = media.coverImage.isEmpty
        ? placeholder
        : ThadamMediaImage(
            isAdult: isAdult,
            imageUrl: media.coverImage,
            fit: BoxFit.cover,
            placeholder: (_, _) => placeholder,
            errorWidget: (_, _, _) => placeholder,
          );
    return ClipRRect(borderRadius: BorderRadius.circular(8), child: image);
  }
}
