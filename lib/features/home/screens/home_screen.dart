import 'package:thadam/features/browse/widgets/browse_media_card.dart';
import 'package:thadam/features/streaming/widgets/streaming_service_badges.dart';
import 'package:thadam/core/theme/season_palette.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:thadam/core/widgets/design/thadam_media_image.dart';
import 'package:shimmer/shimmer.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/theme/app_typography.dart';
import 'package:thadam/core/motion/app_motion.dart';
import 'package:thadam/core/constants/app_constants.dart';
import 'package:thadam/core/di/service_locator.dart';
import 'package:thadam/core/widgets/design/thadam_refresh_indicator.dart';
import 'package:thadam/features/auth/services/auth_service.dart';
import 'package:thadam/features/home/services/home_service.dart';
import 'package:thadam/features/home/models/home_models.dart';
import 'package:thadam/features/home/widgets/interest_stacks.dart';
import 'package:thadam/features/browse/models/browse_models.dart';
import 'package:thadam/features/browse/screens/browse_screen.dart';
import 'package:thadam/features/detail/screens/media_detail_screen.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/features/settings/screens/accounts_settings_screen.dart';
import 'package:thadam/core/widgets/design/thadam_nav.dart';

enum _HomeMediaType { anime, manga }

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final HomeService _service = getIt<HomeService>();
  HomeData? _animeData;
  HomeData? _mangaData;
  static const _cacheLifetime = Duration(minutes: 5);
  final _pending = <_HomeMediaType, Future<void>>{};
  final _loadedAt = <_HomeMediaType, DateTime>{};
  final _errors = <_HomeMediaType, String>{};
  final _loadedPreferences = <_HomeMediaType, (bool, String)>{};
  _HomeMediaType _activeType = _HomeMediaType.anime;

  HomeData? get _data =>
      _activeType == _HomeMediaType.anime ? _animeData : _mangaData;
  late bool _showAdult;

  @override
  void initState() {
    super.initState();
    _showAdult = SettingsManager().showAdultContent;
    SettingsManager().addListener(_onContentSettingsChanged);
    _load();
  }

  @override
  void dispose() {
    SettingsManager().removeListener(_onContentSettingsChanged);
    super.dispose();
  }

  Future<void> _onContentSettingsChanged() async {
    final showAdult = SettingsManager().showAdultContent;
    if (_showAdult == showAdult) return;
    _showAdult = showAdult;
    await _pending[_activeType];
    if (mounted) await _load();
  }

  Future<void> _load({bool refresh = false}) {
    final type = _activeType;
    final pending = _pending[type];
    if (pending != null) return pending;
    final settings = SettingsManager();
    final preferences = (
      settings.showAdultContent,
      settings.defaultTitleLanguage.name,
    );
    final loadedAt = _loadedAt[type];
    if (!refresh &&
        loadedAt != null &&
        _loadedPreferences[type] == preferences &&
        DateTime.now().difference(loadedAt) < _cacheLifetime) {
      return Future<void>.value();
    }

    final request = _loadFeed(type, preferences, refresh: refresh).whenComplete(
      () {
        _pending.remove(type);
        if (mounted) setState(() {});
      },
    );
    setState(() {
      _errors.remove(type);
      _pending[type] = request;
    });
    return request;
  }

  Future<void> _loadFeed(
    _HomeMediaType type,
    (bool, String) preferences, {
    required bool refresh,
  }) async {
    try {
      final data = await _service.fetchHome(
        type: type == _HomeMediaType.anime ? 'ANIME' : 'MANGA',
        refresh: refresh,
        onAvailable: (data) {
          if (mounted && _showAdult == preferences.$1) {
            setState(() => _storeFeed(type, data));
          }
        },
      );
      if (!mounted || _showAdult != preferences.$1) return;
      setState(() {
        _storeFeed(type, data);
        _loadedAt[type] = DateTime.now();
        _loadedPreferences[type] = preferences;
      });
    } catch (error) {
      if (mounted && _showAdult == preferences.$1) {
        setState(() => _errors[type] = error.toString());
      }
    }
  }

  void _storeFeed(_HomeMediaType type, HomeData data) {
    if (type == _HomeMediaType.anime) {
      _animeData = data;
    } else {
      _mangaData = data;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([SettingsManager(), getIt<AuthService>()]),
      builder: (context, _) {
        final colors = context.thadamColors;
        final data = _data?.filter(SettingsManager().allowsMedia);
        final loading = _pending.containsKey(_activeType);
        final hasTitles = data?.hasTitles ?? false;
        final error = _errors[_activeType];

        return Scaffold(
          backgroundColor: colors.background,
          body: ThadamRefreshIndicator(
            onRefresh: () => _load(refresh: true),
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                _buildAppBar(colors),
                if (loading && !hasTitles)
                  SliverToBoxAdapter(child: _ShimmerHome(colors: colors)),
                if (!hasTitles && (error != null || !loading))
                  SliverToBoxAdapter(
                    child: _ErrorState(
                      error: error ?? 'No titles were returned.',
                      onRetry: () => _load(refresh: true),
                    ),
                  ),
                if (data != null && data.trending.isNotEmpty)
                  SliverToBoxAdapter(
                    child: _FeaturedCarousel(
                      key: ValueKey((_activeType, _showAdult)),
                      items: data.trending.take(8).toList(),
                    ),
                  ),
                if (!loading || hasTitles) ...[
                  SliverToBoxAdapter(
                    child: _SeasonCards(
                      mediaType: _activeType == _HomeMediaType.anime
                          ? 'ANIME'
                          : 'MANGA',
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: InterestStacksSection(
                      anime: _activeType == _HomeMediaType.anime,
                      showAdultContent: SettingsManager().showAdultContent,
                    ),
                  ),
                ],
                if (data != null) ...[
                  if (getIt<AuthService>().isLoggedIn &&
                      data.recommended.isNotEmpty) ...[
                    const _SectionHeader('RECOMMENDED FROM COMPLETED'),
                    _HorizontalMediaRail(items: data.recommended),
                  ],
                  if (data.trending.isNotEmpty) ...[
                    _SectionHeader(
                      (_activeType == _HomeMediaType.anime
                          ? 'TRENDING ANIME'
                          : 'TRENDING MANGA'),
                    ),
                    _HorizontalMediaRail(items: data.trending),
                  ],
                  if (data.popularThisSeason.isNotEmpty) ...[
                    _SectionHeader('POPULAR THIS SEASON'),
                    _HorizontalMediaRail(items: data.popularThisSeason),
                  ],
                  if (data.upcomingNextSeason.isNotEmpty) ...[
                    _SectionHeader('UPCOMING NEXT SEASON'),
                    _HorizontalMediaRail(items: data.upcomingNextSeason),
                  ],
                  if (data.mostPopular.isNotEmpty) ...[
                    const _SectionHeader('MOST POPULAR'),
                    _HorizontalMediaRail(items: data.mostPopular),
                  ],
                  if (data.topRated.isNotEmpty) ...[
                    const _SectionHeader('TOP RATED'),
                    _HorizontalMediaRail(items: data.topRated),
                  ],
                ],
                SliverToBoxAdapter(
                  child: SizedBox(height: context.bottomBarPadding),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildAppBar(ThadamColors colors) {
    final activeProvider = SettingsManager().activeProvider;

    return SliverAppBar(
      floating: true,
      backgroundColor: colors.background,
      elevation: 0,
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'THADAM',
            style: AppTypography.display(color: colors.accent, fontSize: 22),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AccountsSettingsScreen()),
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
              decoration: BoxDecoration(
                color: colors.accent.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: colors.accent.withValues(alpha: 0.35),
                  width: 0.5,
                ),
              ),
              child: Text(
                activeProvider.displayName.toUpperCase(),
                style: AppTypography.display(
                  color: colors.accent,
                  fontSize: 10,
                ),
              ),
            ),
          ),
        ],
      ),
      actions: [
        Container(
          height: 38,
          margin: const EdgeInsets.only(right: 12),
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: colors.surfaceRaised,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: colors.border.withValues(alpha: 0.6)),
          ),
          child: Row(
            children: [
              _homeTypeIcon(
                colors,
                LucideIcons.tv,
                _HomeMediaType.anime,
                'Anime',
              ),
              _homeTypeIcon(
                colors,
                LucideIcons.book_open,
                _HomeMediaType.manga,
                'Manga',
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _homeTypeIcon(
    ThadamColors colors,
    IconData icon,
    _HomeMediaType type,
    String tooltip,
  ) {
    final selected = _activeType == type;

    final button = Tooltip(
      message: tooltip,
      child: IconButton(
        visualDensity: VisualDensity.compact,
        onPressed: () {
          if (selected) return;
          setState(() => _activeType = type);
          _load();
        },
        style: IconButton.styleFrom(
          backgroundColor: selected
              ? colors.selectedControlFill(colors.accent)
              : Colors.transparent,
          foregroundColor: selected
              ? colors.selectedControlInk(colors.accent)
              : colors.textMuted,
          minimumSize: const Size(34, 34),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        icon: Icon(icon, size: 17),
      ),
    );

    return button;
  }
}

class _SeasonCards extends StatelessWidget {
  final String mediaType;

  const _SeasonCards({required this.mediaType});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final current = _seasonFor(now);
    final seasonDetails = [
      ('Winter', LucideIcons.snowflake, 'Jan–Mar'),
      ('Spring', LucideIcons.flower_2, 'Apr–Jun'),
      ('Summer', LucideIcons.sun, 'Jul–Sep'),
      ('Fall', LucideIcons.leaf, 'Oct–Dec'),
    ];
    final currentIndex = seasonDetails.indexWhere(
      (season) => season.$1 == current.$1,
    );
    final cards = List.generate(seasonDetails.length, (offset) {
      final seasonIndex = (currentIndex + offset) % seasonDetails.length;
      final season = seasonDetails[seasonIndex];
      return (
        label: season.$1,
        season: season.$1.toUpperCase(),
        year: seasonIndex < currentIndex ? current.$2 + 1 : current.$2,
        icon: season.$2,
        months: season.$3,
        isCurrent: seasonIndex == currentIndex,
      );
    });

    return SizedBox(
      height: 46 + MediaQuery.textScalerOf(context).scale(30),
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemBuilder: (context, index) {
          final card = cards[index];
          return _SeasonCard(
            title: card.label,
            subtitle: '${card.year} · ${card.months}',
            icon: card.icon,
            color: seasonColors[card.season]!,
            isCurrent: card.isCurrent,
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => BrowseScreen(
                    initialFilter: BrowseFilter(
                      type: mediaType,
                      season: card.season,
                      year: card.year,
                      sort: 'POPULARITY_DESC',
                    ),
                  ),
                ),
              );
            },
          );
        },
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemCount: cards.length,
      ),
    );
  }

  (String, int) _seasonFor(DateTime date) {
    if (date.month <= 3) return ('Winter', date.year);
    if (date.month <= 6) return ('Spring', date.year);
    if (date.month <= 9) return ('Summer', date.year);
    return ('Fall', date.year);
  }
}

class _SeasonCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final bool isCurrent;
  final VoidCallback onTap;

  const _SeasonCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.isCurrent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    final tint = colors.isDark ? color : Color.lerp(color, colors.text, 0.50)!;
    final theme = Theme.of(context).textTheme;
    return ThadamTappable(
      onTap: onTap,
      child: Container(
        width: 28 + MediaQuery.textScalerOf(context).scale(120),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: Color.lerp(colors.surface, color, isCurrent ? 0.10 : 0.03),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: isCurrent ? tint : colors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 14,
                  backgroundColor: color.withValues(alpha: 0.16),
                  child: Icon(icon, color: tint, size: 15),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.titleSmall,
                  ),
                ),
              ],
            ),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.bodySmall?.copyWith(color: tint),
            ),
          ],
        ),
      ),
    );
  }
}

class _SpotlightHero extends StatelessWidget {
  final MediaItem item;
  const _SpotlightHero({required this.item});

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;

    return ThadamTappable(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) =>
                MediaDetailScreen(mediaId: item.id, initialItem: item),
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        height: 190,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppConstants.cardRadius),
          color: colors.surfaceRaised,
          boxShadow: [
            BoxShadow(
              color: colors.shadow,
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ThadamMediaImage(
              isAdult: item.isAdult,
              imageUrl: item.bannerImage ?? item.coverImage,
              fit: BoxFit.cover,
            ),
            // Gradient scrim
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.85),
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
            if (item.streamingServices.isNotEmpty)
              Positioned(
                top: 12,
                right: 12,
                child: StreamingServiceBadges(services: item.streamingServices),
              ),
            Positioned(
              bottom: 16,
              left: 16,
              right: 16,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: ThadamMediaImage(
                      isAdult: item.isAdult,
                      imageUrl: item.coverImage,
                      width: 55,
                      height: 78,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: colors.accent,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'FEATURED',
                            style: AppTypography.monoLabel(
                              color: colors.onAccent,
                              fontSize: 9,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          item.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.sans(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader(this.title);

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
        child: Text(
          title,
          style: AppTypography.monoLabel(color: colors.textMuted, fontSize: 11),
        ),
      ),
    );
  }
}

class _HorizontalMediaRail extends StatelessWidget {
  const _HorizontalMediaRail({required this.items});

  final List<MediaItem> items;

  @override
  Widget build(BuildContext context) {
    const width = 116.0;
    final height =
        width / BrowseMediaCard.posterRatio +
        BrowseMediaCard.titleGap +
        BrowseMediaCard.titleHeight(context);

    return SliverToBoxAdapter(
      child: SizedBox(
        height: height,
        child: ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          scrollDirection: Axis.horizontal,
          itemCount: items.length,
          separatorBuilder: (_, _) => const SizedBox(width: 10),
          itemBuilder: (context, index) {
            final item = items[index];
            return SizedBox(
              width: width,
              child: ThadamEntrance(
                index: index,
                child: BrowseMediaCard(
                  item: item,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => MediaDetailScreen(
                        mediaId: item.id,
                        initialItem: item,
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ShimmerHome extends StatelessWidget {
  final ThadamColors colors;
  const _ShimmerHome({required this.colors});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Shimmer.fromColors(
        baseColor: colors.surfaceRaised,
        highlightColor: colors.surface,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 180,
              decoration: BoxDecoration(
                color: colors.surfaceRaised,
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            const SizedBox(height: 20),
            Container(
              height: 14,
              width: 120,
              decoration: BoxDecoration(
                color: colors.surfaceRaised,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 180,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: 5,
                itemBuilder: (_, __) => Container(
                  width: 110,
                  margin: const EdgeInsets.only(right: 8),
                  decoration: BoxDecoration(
                    color: colors.surfaceRaised,
                    borderRadius: BorderRadius.circular(
                      AppConstants.cardRadius,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  final String error;
  final VoidCallback onRetry;
  const _ErrorState({required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(LucideIcons.wifi_off, size: 41, color: colors.textMuted),
          const SizedBox(height: 16),
          Text(
            'Failed to load',
            style: AppTypography.sans(
              color: colors.text,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            error,
            textAlign: TextAlign.center,
            style: AppTypography.sans(color: colors.textMuted, fontSize: 13),
          ),
          const SizedBox(height: 24),
          ElevatedButton(onPressed: onRetry, child: const Text('RETRY')),
        ],
      ),
    );
  }
}

class _FeaturedCarousel extends StatefulWidget {
  final List<MediaItem> items;
  const _FeaturedCarousel({super.key, required this.items});
  @override
  State<_FeaturedCarousel> createState() => _FeaturedCarouselState();
}

class _FeaturedCarouselState extends State<_FeaturedCarousel>
    with WidgetsBindingObserver {
  final _controller = PageController();
  Timer? _timer;
  int _index = 0;
  bool _resumed = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted ||
          !_resumed ||
          widget.items.length < 2 ||
          !_controller.hasClients ||
          !TickerMode.of(context) ||
          ModalRoute.of(context)?.isCurrent == false ||
          _controller.position.isScrollingNotifier.value) {
        return;
      }
      _controller.animateToPage(
        (_index + 1) % widget.items.length,
        duration: const Duration(milliseconds: 550),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _resumed = state == AppLifecycleState.resumed;
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      SizedBox(
        height: 220,
        child: PageView.builder(
          controller: _controller,
          itemCount: widget.items.length,
          onPageChanged: (index) => setState(() => _index = index),
          itemBuilder: (_, index) => _SpotlightHero(item: widget.items[index]),
        ),
      ),
      if (widget.items.length > 1)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < widget.items.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == _index ? 16 : 5,
                  height: 5,
                  decoration: BoxDecoration(
                    color: i == _index
                        ? context.thadamColors.accent
                        : context.thadamColors.border,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
            ],
          ),
        ),
    ],
  );
}
