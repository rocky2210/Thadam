import 'package:thadam/core/widgets/design/thadam_icon_toggle.dart';
import 'package:thadam/core/widgets/design/thadam_search_field.dart';
import 'package:thadam/features/streaming/widgets/streaming_service_badges.dart';
import 'package:thadam/core/theme/season_palette.dart';
import 'package:thadam/core/widgets/design/thadam_outline_chip.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:thadam/core/widgets/design/thadam_spinner.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:thadam/core/widgets/design/thadam_media_image.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/theme/app_typography.dart';
import 'package:thadam/core/motion/app_motion.dart';
import 'package:thadam/core/constants/app_constants.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/core/di/service_locator.dart';
import 'package:thadam/core/network/anilist_client.dart';
import 'package:thadam/features/browse/services/browse_service.dart';
import 'package:thadam/features/browse/models/browse_models.dart';
import 'package:thadam/features/browse/widgets/browse_media_card.dart';
import 'package:thadam/features/home/models/home_models.dart';
import 'package:thadam/core/widgets/design/thadam_refresh_indicator.dart';
import 'package:thadam/core/widgets/design/thadam_nav.dart';
import 'package:thadam/features/detail/screens/media_detail_screen.dart';

class BrowseScreen extends StatefulWidget {
  final BrowseFilter? initialFilter;

  const BrowseScreen({super.key, this.initialFilter});

  @override
  State<BrowseScreen> createState() => _BrowseScreenState();
}

class _BrowseScreenState extends State<BrowseScreen> {
  final BrowseService _service = getIt<BrowseService>();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();

  BrowseFilter _filter = BrowseFilter();
  List<MediaItem> _items = [];
  PageInfo? _pageInfo;
  bool _loading = false;
  bool _loadingMore = false;
  bool _loadMoreFailed = false;
  bool _loadMoreQueued = false;
  int _resultsVersion = 0;
  final _loadedIds = <int>{};
  int _requestGeneration = 0;
  String? _error;
  Timer? _debounce;
  Timer? _rateLimitTimer;
  bool _gridView = true;
  bool _top100 = false;

  @override
  void initState() {
    super.initState();
    _filter = (widget.initialFilter ?? BrowseFilter()).copyWith(
      isAdult: SettingsManager().showAdultContent,
    );
    _searchController.text = _filter.search ?? '';
    SettingsManager().addListener(_onContentSettingsChanged);
    _fetchPage(page: 1);
  }

  void _onContentSettingsChanged() {
    final showAdult = SettingsManager().showAdultContent;
    if (_filter.isAdult == showAdult) return;
    _fetchPage(page: 1);
  }

  bool get _canLoadMore =>
      !_loading &&
      !_loadingMore &&
      !(_rateLimitTimer?.isActive ?? false) &&
      !(_debounce?.isActive ?? false) &&
      (_pageInfo?.hasNextPage ?? false) &&
      (!_top100 || _items.length < 100);

  bool _onResultsScroll(ScrollNotification notification) {
    if (notification.depth != 0 ||
        notification.metrics.axis != Axis.vertical ||
        notification.metrics.extentAfter > 160 ||
        (_loadMoreQueued || _loadMoreFailed) ||
        !_canLoadMore) {
      return false;
    }

    if (notification is ScrollEndNotification ||
        (notification is ScrollUpdateNotification &&
            (notification.scrollDelta ?? 0) > 0)) {
      _loadMoreQueued = true;
      final generation = _requestGeneration;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _loadMoreQueued = false;
        if (mounted && generation == _requestGeneration && _canLoadMore) {
          _loadMore();
        }
      });
    }
    return false;
  }

  void _loadMore() {
    if (!_canLoadMore) return;
    _fetchPage(page: _pageInfo!.currentPage + 1, isMore: true);
  }

  Future<void> _fetchPage({
    required int page,
    bool isMore = false,
    bool refresh = false,
    bool retryOnRateLimit = true,
  }) async {
    _rateLimitTimer?.cancel();
    final generation = isMore ? _requestGeneration : ++_requestGeneration;
    if (!isMore) {
      _debounce?.cancel();
      final search = _searchController.text.trim();
      _filter.search = search.isEmpty ? null : search;
      _filter.isAdult = SettingsManager().showAdultContent;
      if (!_filter.isAdult) _filter.genres.remove('Hentai');
    }
    final requestFilter = _filter.copyWith();
    final priorPage = _pageInfo;
    PageInfo? cachedPage;

    setState(() {
      _loadMoreFailed = false;
      _loadingMore = isMore;
      if (!isMore) {
        _pageInfo = null;
        if (!refresh) _resultsVersion++;
        _loading = !refresh || _items.isEmpty;
        _error = null;
      }
    });

    try {
      final result = await _service.fetchMedia(
        requestFilter,
        page: page,
        refresh: refresh,
        onCached: (cached) {
          if (!mounted ||
              generation != _requestGeneration ||
              isMore ||
              (refresh && _items.isNotEmpty)) {
            return;
          }
          setState(() {
            final visible = cached.items.where(
              (item) => requestFilter.isAdult || item.isAdult == false,
            );
            _items = (_top100 ? visible.take(100) : visible).toList();
            _loadedIds
              ..clear()
              ..addAll(_items.map((item) => item.id));
            cachedPage = cached.pageInfo;
            _loading = false;
          });
        },
      );
      if (!mounted || generation != _requestGeneration) return;
      setState(() {
        if (!isMore) {
          _items = [];
          _loadedIds.clear();
        }
        final newItems = result.items.where(
          (item) =>
              (requestFilter.isAdult || item.isAdult == false) &&
              _loadedIds.add(item.id),
        );
        _items.addAll(_top100 ? newItems.take(100 - _items.length) : newItems);
        _pageInfo = result.pageInfo;
        _loading = false;
        _loadingMore = false;
      });
    } on AnilistRateLimitException catch (error) {
      if (!mounted || generation != _requestGeneration) return;
      final wait = error.retryAt.difference(DateTime.now());
      _rateLimitTimer = Timer(wait, () {
        if (!mounted || generation != _requestGeneration) return;
        if (retryOnRateLimit &&
            TickerMode.of(context) &&
            ModalRoute.of(context)?.isCurrent != false) {
          _fetchPage(
            page: page,
            isMore: isMore,
            refresh: refresh,
            retryOnRateLimit: false,
          );
        } else {
          setState(() => _rateLimitTimer = null);
        }
      });
      setState(() {
        _loading = false;
        _loadingMore = false;
        if (isMore) {
          _loadMoreFailed = true;
        } else if (cachedPage != null) {
          _pageInfo = cachedPage;
        } else if (refresh && _items.isNotEmpty) {
          _pageInfo = priorPage;
        } else {
          _error = error.message;
        }
      });
    } catch (error) {
      if (!mounted || generation != _requestGeneration) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        if (isMore) {
          _loadMoreFailed = true;
        } else if (cachedPage != null) {
          _pageInfo = cachedPage;
        } else if (refresh && _items.isNotEmpty) {
          _pageInfo = priorPage;
        } else {
          _error = error.toString();
        }
      });
    }
  }

  void _onSearchChanged(String _) {
    _debounce?.cancel();
    _rateLimitTimer?.cancel();
    _debounce = Timer(AppConstants.debounceDelay, () => _fetchPage(page: 1));
    setState(() {
      _requestGeneration++;
      _loadingMore = false;
      _loadMoreFailed = false;
      _pageInfo = null;
    });
  }

  void _openFilterSheet() {
    _searchFocusNode.unfocus();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      useSafeArea: true,
      builder: (ctx) => _FilterBottomSheet(
        initialFilter: _filter,
        top100: _top100,
        onApply: (newFilter, top100) {
          setState(() {
            _filter = newFilter;
            _top100 = top100;
          });
          _fetchPage(page: 1);
        },
      ),
    );
  }

  @override
  void dispose() {
    SettingsManager().removeListener(_onContentSettingsChanged);
    _debounce?.cancel();
    _rateLimitTimer?.cancel();
    _searchController.dispose();
    _searchFocusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    final settings = SettingsManager();
    final anime = _filter.type == 'ANIME';
    final searchHeight =
        50.0 +
        (MediaQuery.textScalerOf(context).scale(14) - 14).clamp(0.0, 30.0);
    final quickFilterHeight =
        36.0 +
        (MediaQuery.textScalerOf(context).scale(14) - 14).clamp(0.0, 24.0);
    final activeFilters =
        _filter.genres.length +
        _filter.tags.length +
        (_filter.season != null ? 1 : 0) +
        (_filter.format != null ? 1 : 0) +
        (_filter.status != null ? 1 : 0) +
        (_filter.year != null ? 1 : 0);

    return Scaffold(
      backgroundColor: colors.background,
      body: NestedScrollView(
        controller: _scrollController,
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          SliverAppBar(
            pinned: true,
            floating: true,
            backgroundColor: colors.background,
            elevation: 0,
            toolbarHeight: 76,
            titleSpacing: 16,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Browse',
                  style: AppTypography.sans(color: colors.text, fontSize: 26),
                ),
                const SizedBox(height: 3),
                Text(
                  _loading
                      ? (anime ? 'Anime' : 'Manga')
                      : '${anime ? 'Anime' : 'Manga'} \u00b7 ${_items.length} results',
                  style: AppTypography.sans(
                    color: colors.textMuted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                icon: Stack(
                  children: [
                    Icon(LucideIcons.sliders_horizontal, color: colors.text),
                    if (activeFilters > 0)
                      Positioned(
                        right: 0,
                        top: 0,
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: colors.accent,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
                onPressed: _openFilterSheet,
                tooltip: 'Filters',
              ),
            ],
            bottom: PreferredSize(
              preferredSize: Size.fromHeight(
                32 +
                    ThadamIconToggle.height +
                    searchHeight +
                    quickFilterHeight +
                    (activeFilters > 0 ? 48 : 0),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        ThadamIconToggle(
                          first: (LucideIcons.layout_grid, 'Grid view'),
                          second: (LucideIcons.list, 'List view'),
                          firstSelected: _gridView,
                          onChanged: (grid) => setState(() => _gridView = grid),
                        ),
                        ThadamIconToggle(
                          first: (LucideIcons.clapperboard, 'Anime'),
                          second: (LucideIcons.book_open, 'Manga'),
                          firstSelected: anime,
                          onChanged: (showAnime) =>
                              _selectType(showAnime ? 'ANIME' : 'MANGA'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: searchHeight,
                      child: ThadamSearchField(
                        controller: _searchController,
                        focusNode: _searchFocusNode,
                        hint: anime ? 'Search anime...' : 'Search manga...',
                        onChanged: _onSearchChanged,
                        onClear: _searchController.text.isEmpty
                            ? null
                            : () {
                                _searchController.clear();
                                _fetchPage(page: 1);
                              },
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (activeFilters > 0) _activeFilterChips(),
                    SizedBox(
                      height: quickFilterHeight,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          _quickFilterChip(
                            LucideIcons.flame,
                            'Trending',
                            'TRENDING_DESC',
                          ),
                          const SizedBox(width: 8),
                          _quickFilterChip(
                            LucideIcons.trending_up,
                            'Popular',
                            'POPULARITY_DESC',
                          ),
                          const SizedBox(width: 8),
                          _quickFilterChip(
                            LucideIcons.star,
                            'Top Rated',
                            'SCORE_DESC',
                          ),
                          const SizedBox(width: 8),
                          _quickFilterChip(
                            LucideIcons.trophy,
                            'Top 100',
                            'SCORE_DESC',
                            top100: true,
                          ),
                          const SizedBox(width: 8),
                          if (anime)
                            _quickFilterChip(
                              LucideIcons.radio,
                              'Airing',
                              'POPULARITY_DESC',
                              status: 'RELEASING',
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
        body: _loading
            ? const Center(child: ThadamSpinner())
            : _error != null
            ? _buildError(colors)
            : _items.isEmpty
            ? _buildEmpty(colors)
            : ThadamRefreshIndicator(
                onRefresh: () => _fetchPage(page: 1, refresh: true),
                child: NotificationListener<ScrollNotification>(
                  onNotification: _onResultsScroll,
                  child: _gridView
                      ? _buildGrid(settings.resolvedBrowseGridColumnCount)
                      : _buildList(),
                ),
              ),
      ),
    );
  }

  Widget _activeFilterChips() {
    final colors = context.thadamColors;
    Widget chip(String text, VoidCallback clear, {Color? tint}) {
      final accent = tint ?? colors.accent;
      final foreground = colors.selectedControlInk(accent);
      return InputChip(
        label: Text(text),
        labelStyle: TextStyle(color: foreground),
        backgroundColor: colors.selectedControlFill(accent),
        side: BorderSide(color: accent.withValues(alpha: .55)),
        deleteIconColor: foreground,
        onDeleted: () {
          setState(clear);
          _fetchPage(page: 1);
        },
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SizedBox(
        height: 40,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            for (final genre in _filter.genres)
              chip(genre, () => _filter.genres.remove(genre)),
            for (final tag in _filter.tags)
              chip(tag, () => _filter.tags.remove(tag)),
            if (_filter.format != null)
              chip(
                _filter.format!.replaceAll('_', ' '),
                () => _filter.format = null,
              ),
            if (_filter.season != null)
              chip(
                _filter.season!,
                () => _filter.season = null,
                tint: seasonColors[_filter.season],
              ),
            if (_filter.year != null)
              chip('${_filter.year}', () {
                _filter.year = null;
                if (_filter.type == 'MANGA') _filter.season = null;
              }),
            if (_filter.status != null)
              chip(
                _filter.status!.replaceAll('_', ' '),
                () => _filter.status = null,
              ),
            ActionChip(
              label: const Text('Clear all'),
              avatar: const Icon(LucideIcons.x, size: 15),
              onPressed: () {
                _top100 = false;
                setState(
                  () => _filter = BrowseFilter(
                    type: _filter.type,
                    search: _searchController.text,
                    isAdult: SettingsManager().showAdultContent,
                  ),
                );
                _fetchPage(page: 1);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _selectType(String type) {
    if (_filter.type == type) return;
    setState(() {
      _filter.type = type;
      _filter.season = null;
      _filter.format = null;
      _filter.isAdult = SettingsManager().showAdultContent;
    });
    _fetchPage(page: 1);
  }

  Widget _quickFilterChip(
    IconData icon,
    String label,
    String sort, {
    String? status,
    bool top100 = false,
  }) {
    final selected =
        _filter.sort == sort && _filter.status == status && _top100 == top100;
    return ThadamOutlineChip(
      icon: icon,
      label: label,
      selected: selected,
      vibrant: true,
      onTap: () {
        setState(() {
          _top100 = top100;
          _filter.sort = sort;
          _filter.status = status;
          _filter.isAdult = SettingsManager().showAdultContent;
        });
        _fetchPage(page: 1);
      },
    );
  }

  void _openMedia(MediaItem item) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MediaDetailScreen(mediaId: item.id, initialItem: item),
      ),
    );
  }

  Widget _buildGrid(int colCount) {
    final cols = colCount > 0 ? colCount : 3;
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = (constraints.maxWidth - 32 - 10 * (cols - 1)) / cols;
        return CustomScrollView(
          key: ValueKey(('grid', _resultsVersion)),
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              sliver: SliverGrid.builder(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: cols,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 16,
                  mainAxisExtent:
                      cardWidth / BrowseMediaCard.posterRatio +
                      BrowseMediaCard.titleGap +
                      BrowseMediaCard.titleHeight(context),
                ),
                itemCount: _items.length,
                itemBuilder: (context, index) {
                  final item = _items[index];
                  return BrowseMediaCard(
                    key: ValueKey(item.id),
                    item: item,
                    onTap: () => _openMedia(item),
                  );
                },
              ),
            ),
            _paginationFooter(),
          ],
        );
      },
    );
  }

  Widget _buildList() {
    return CustomScrollView(
      key: ValueKey(('list', _resultsVersion)),
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          sliver: SliverList.builder(
            itemCount: _items.length,
            itemBuilder: (context, index) {
              final item = _items[index];
              return _BrowseListRow(
                key: ValueKey(item.id),
                item: item,
                onTap: () => _openMedia(item),
              );
            },
          ),
        ),
        _paginationFooter(),
      ],
    );
  }

  Widget _paginationFooter() {
    return SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.only(bottom: context.bottomBarPadding),
        child: _rateLimitTimer?.isActive == true
            ? const Padding(
                padding: EdgeInsets.all(16),
                child: Center(
                  child: Text('Waiting for AniList to allow more requests.'),
                ),
              )
            : _loadingMore
            ? const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: ThadamSpinner()),
              )
            : _loadMoreFailed
            ? Center(
                child: TextButton(
                  onPressed: _loadMore,
                  child: const Text('Retry loading more'),
                ),
              )
            : const SizedBox.shrink(),
      ),
    );
  }

  Widget _buildEmpty(ThadamColors colors) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(LucideIcons.search_x, size: 48, color: colors.textMuted),
          const SizedBox(height: 16),
          Text(
            'NO RESULTS FOUND',
            style: AppTypography.display(color: colors.text, fontSize: 16),
          ),
          const SizedBox(height: 8),
          Text(
            'Try adjusting your search query or filters',
            style: AppTypography.sans(color: colors.textMuted, fontSize: 13),
          ),
          if (_pageInfo?.hasNextPage == true)
            _loadingMore
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: ThadamSpinner(),
                  )
                : TextButton(
                    onPressed: _loadMore,
                    child: Text(
                      _loadMoreFailed ? 'Retry loading more' : 'Load more',
                    ),
                  ),
        ],
      ),
    );
  }

  Widget _buildError(ThadamColors colors) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(LucideIcons.wifi_off, size: 41, color: colors.error),
            const SizedBox(height: 16),
            Text(
              'FAILED TO BROWSE',
              style: AppTypography.sans(
                color: colors.text,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _rateLimitTimer?.isActive == true
                  ? 'AniList is temporarily limiting requests. Browse will retry after the cooldown.'
                  : _error ?? '',
              textAlign: TextAlign.center,
              style: AppTypography.sans(color: colors.textMuted, fontSize: 12),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _rateLimitTimer?.isActive == true
                  ? null
                  : () => _fetchPage(page: 1),
              child: const Text('RETRY'),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Filter Bottom Sheet ──────────────────────────────────────────────────────

class _FilterBottomSheet extends StatefulWidget {
  final BrowseFilter initialFilter;
  final bool top100;
  final void Function(BrowseFilter filter, bool top100) onApply;

  const _FilterBottomSheet({
    required this.initialFilter,
    required this.top100,
    required this.onApply,
  });

  @override
  State<_FilterBottomSheet> createState() => _FilterBottomSheetState();
}

class _FilterBottomSheetState extends State<_FilterBottomSheet> {
  late BrowseFilter _f;
  late bool _top100;
  List<String> _genres = [];
  static const _featuredTags = [
    'Isekai',
    'School',
    'Coming of Age',
    'Historical',
    'Magic',
    'Super Power',
    'Reincarnation',
    'Demons',
    'Urban Fantasy',
    'Time Manipulation',
    'Cyberpunk',
    'Family Life',
  ];
  static const _mangaTags = ['Full Color', 'Long Strip', 'Villainess'];

  static const formats = {
    'TV': 'TV',
    'TV_SHORT': 'TV Short',
    'MOVIE': 'Movie',
    'SPECIAL': 'Special',
    'OVA': 'OVA',
    'ONA': 'ONA',
    'MUSIC': 'Music',
    'MANGA': 'Manga',
    'NOVEL': 'Novel',
    'ONE_SHOT': 'One Shot',
  };
  static const sorts = {
    'TRENDING_DESC': ('Trending', LucideIcons.flame),
    'POPULARITY_DESC': ('Popular', LucideIcons.trending_up),
    'SCORE_DESC': ('Top Rated', LucideIcons.star),
    'FAVOURITES_DESC': ('Most favorited', LucideIcons.heart),
    'START_DATE_DESC': ('Newest releases', LucideIcons.arrow_down),
    'START_DATE': ('Oldest releases', LucideIcons.arrow_up),
    'TITLE_ROMAJI': ('Title A–Z', LucideIcons.arrow_up_down),
  };

  @override
  void initState() {
    super.initState();
    _f = widget.initialFilter.copyWith();
    _top100 = widget.top100;
    getIt<BrowseService>().fetchGenres().then((genres) {
      if (mounted) setState(() => _genres = genres);
    });
  }

  Widget _chip(
    String label,
    bool selected,
    VoidCallback toggle, {
    Color? tint,
    IconData? icon,
  }) => ThadamOutlineChip(
    label: label,
    selected: selected,
    vibrant: true,
    onTap: () => setState(toggle),
    tint: tint,
    icon: icon,
  );

  Widget _section(String label, List<Widget> chips) => Padding(
    padding: const EdgeInsets.only(bottom: 22),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTypography.sans(
            color: context.thadamColors.textMuted,
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: chips),
      ],
    ),
  );

  void _toggle(List<String> values, String value) {
    values.contains(value) ? values.remove(value) : values.add(value);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    final anime = _f.type == 'ANIME';
    final tagOptions = {
      ..._featuredTags,
      if (!anime) ..._mangaTags,
      ...widget.initialFilter.tags,
    };
    final airing =
        anime &&
        !_top100 &&
        _f.status == 'RELEASING' &&
        _f.sort == 'POPULARITY_DESC';
    final year = DateTime.now().year;
    return Container(
      height: MediaQuery.sizeOf(context).height * .88,
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: colors.border,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Filters',
                    style: AppTypography.sans(color: colors.text, fontSize: 24),
                  ),
                ),
                IconButton(
                  tooltip: 'Close filters',
                  icon: const Icon(LucideIcons.x),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _section(
                  'Genre',
                  _genres
                      .where(
                        (g) =>
                            SettingsManager().showAdultContent || g != 'Hentai',
                      )
                      .map(
                        (g) => _chip(
                          g,
                          _f.genres.contains(g),
                          () => _toggle(_f.genres, g),
                        ),
                      )
                      .toList(),
                ),
                _section(
                  'Format',
                  formats.entries
                      .where(
                        (e) => anime
                            ? !['MANGA', 'NOVEL', 'ONE_SHOT'].contains(e.key)
                            : ['MANGA', 'NOVEL', 'ONE_SHOT'].contains(e.key),
                      )
                      .map(
                        (e) => _chip(
                          e.value,
                          _f.format == e.key,
                          () => _f.format = _f.format == e.key ? null : e.key,
                        ),
                      )
                      .toList(),
                ),
                _section('Tags', [
                  for (final tag in tagOptions)
                    _chip(
                      tag,
                      _f.tags.contains(tag),
                      () => _toggle(_f.tags, tag),
                    ),
                ]),
                if (anime)
                  _section(
                    'Season',
                    seasonColors.keys
                        .map(
                          (season) => _chip(
                            season[0] + season.substring(1).toLowerCase(),
                            _f.season == season,
                            () =>
                                _f.season = _f.season == season ? null : season,
                            tint: seasonColors[season],
                          ),
                        )
                        .toList(),
                  ),
                Text(
                  'Year',
                  style: TextStyle(color: colors.textMuted, fontSize: 14),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height:
                      ThadamOutlineChip.minHeight *
                      MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 3.0),
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: year + 2 - 1940 + 1,
                    itemBuilder: (context, index) {
                      final y = year + 2 - index;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: _chip('$y', _f.year == y, () {
                          _f.year = _f.year == y ? null : y;
                          if (!anime && _f.year == null) _f.season = null;
                        }),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 22),
                _section(
                  'Status',
                  {
                        'RELEASING': 'Releasing',
                        'FINISHED': 'Finished',
                        'NOT_YET_RELEASED': 'Not yet released',
                        'CANCELLED': 'Cancelled',
                        'HIATUS': 'Hiatus',
                      }.entries
                      .map(
                        (e) => _chip(
                          e.value,
                          _f.status == e.key,
                          () => _f.status = _f.status == e.key ? null : e.key,
                        ),
                      )
                      .toList(),
                ),
                _section('Sort by', [
                  for (final entry in sorts.entries)
                    _chip(
                      entry.value.$1,
                      !_top100 && !airing && _f.sort == entry.key,
                      () {
                        if (airing && entry.key == 'POPULARITY_DESC') {
                          _f.status = null;
                        }
                        _f.sort = entry.key;
                        _top100 = false;
                      },
                      icon: entry.value.$2,
                    ),
                  _chip('Top 100', _top100, () {
                    _f.sort = 'SCORE_DESC';
                    _top100 = true;
                  }, icon: LucideIcons.trophy),
                  if (anime)
                    _chip('Airing', airing, () {
                      _f.sort = 'POPULARITY_DESC';
                      _f.status = 'RELEASING';
                      _top100 = false;
                    }, icon: LucideIcons.radio),
                ]),
              ],
            ),
          ),
          Container(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: colors.border)),
            ),
            padding: const EdgeInsets.all(16),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 44),
                        shape: const StadiumBorder(),
                        side: BorderSide(
                          color: colors.text.withValues(alpha: .29),
                        ),
                      ),
                      onPressed: () => setState(() {
                        _top100 = false;
                        _f = BrowseFilter(
                          type: _f.type,
                          search: widget.initialFilter.search,
                          isAdult: SettingsManager().showAdultContent,
                        );
                      }),
                      child: const Text('Reset'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 44),
                        shape: const StadiumBorder(),
                      ),
                      onPressed: () {
                        _f.isAdult = SettingsManager().showAdultContent;
                        widget.onApply(_f.copyWith(), _top100);
                        Navigator.pop(context);
                      },
                      child: const Text('Apply Filters'),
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
}

class _BrowseListRow extends StatelessWidget {
  final MediaItem item;
  final VoidCallback onTap;

  const _BrowseListRow({super.key, required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    return ThadamTappable(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(AppConstants.cardRadius),
          border: Border.all(color: colors.border),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: ThadamMediaImage(
                isAdult: item.isAdult,
                imageUrl: item.coverImage,
                width: 58,
                height: 82,
                memCacheWidth: (58 * MediaQuery.devicePixelRatioOf(context))
                    .ceil(),
                fadeInDuration: Duration.zero,
                fadeOutDuration: Duration.zero,
                fit: BoxFit.cover,
                errorWidget: (_, __, ___) => Container(
                  width: 58,
                  height: 82,
                  color: colors.surfaceRaised,
                  child: Icon(LucideIcons.image_off, color: colors.textMuted),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.sans(
                      color: colors.text,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (item.format != null)
                        _miniBadge(context, item.format!.replaceAll('_', ' ')),
                      if (item.status != null)
                        _miniBadge(
                          context,
                          item.status!.replaceAll('_', ' '),
                          icon: item.status == 'FINISHED'
                              ? LucideIcons.circle_check
                              : null,
                        ),
                      if (item.streamingServices.isNotEmpty)
                        StreamingServiceBadges(
                          services: item.streamingServices,
                        ),
                      if (item.averageScore != null)
                        _miniBadge(
                          context,
                          '${(item.averageScore! / 10).toStringAsFixed(1)} / 10',
                        ),
                    ],
                  ),
                ],
              ),
            ),
            Icon(LucideIcons.chevron_right, color: colors.textMuted, size: 17),
          ],
        ),
      ),
    );
  }

  Widget _miniBadge(BuildContext context, String text, {IconData? icon}) {
    final colors = context.thadamColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: colors.surfaceRaised,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11, color: colors.textMuted),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              text,
              style: AppTypography.monoLabel(
                color: colors.textMuted,
                fontSize: 10,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
