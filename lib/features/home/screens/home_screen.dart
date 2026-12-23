import 'package:thadam/features/home/widgets/home_layout.dart';
import 'package:thadam/features/home/widgets/featured_carousel.dart';
import 'package:thadam/core/theme/season_palette.dart';
import 'package:flutter/material.dart';
import 'package:thadam/core/widgets/design/thadam_icon_toggle.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/theme/app_typography.dart';
import 'package:thadam/core/motion/app_motion.dart';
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
                  SliverToBoxAdapter(child: HomeShimmer(colors: colors)),
                if (!hasTitles && (error != null || !loading))
                  SliverToBoxAdapter(
                    child: _ErrorState(
                      error: error ?? 'No titles were returned.',
                      onRetry: () => _load(refresh: true),
                    ),
                  ),
                if (data != null && data.trending.isNotEmpty)
                  SliverToBoxAdapter(
                    child: FeaturedCarousel(
                      onTap: _openMedia,
                      key: ValueKey((_activeType, _showAdult)),
                      items: data.trending.take(8).toList(),
                    ),
                  ),
                if (!loading || hasTitles) ...[
                  SliverToBoxAdapter(
                    child: HomeSeasonCards(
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
                    const HomeSectionHeader('RECOMMENDED FROM COMPLETED'),
                    HomeMediaRail(onTap: _openMedia, items: data.recommended),
                  ],
                  if (data.trending.isNotEmpty) ...[
                    HomeSectionHeader(
                      (_activeType == _HomeMediaType.anime
                          ? 'TRENDING ANIME'
                          : 'TRENDING MANGA'),
                    ),
                    HomeMediaRail(onTap: _openMedia, items: data.trending),
                  ],
                  if (data.popularThisSeason.isNotEmpty) ...[
                    HomeSectionHeader('POPULAR THIS SEASON'),
                    HomeMediaRail(
                      onTap: _openMedia,
                      items: data.popularThisSeason,
                    ),
                  ],
                  if (data.upcomingNextSeason.isNotEmpty) ...[
                    HomeSectionHeader('UPCOMING NEXT SEASON'),
                    HomeMediaRail(
                      onTap: _openMedia,
                      items: data.upcomingNextSeason,
                    ),
                  ],
                  if (data.mostPopular.isNotEmpty) ...[
                    const HomeSectionHeader('MOST POPULAR'),
                    HomeMediaRail(onTap: _openMedia, items: data.mostPopular),
                  ],
                  if (data.topRated.isNotEmpty) ...[
                    const HomeSectionHeader('TOP RATED'),
                    HomeMediaRail(onTap: _openMedia, items: data.topRated),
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

  Widget _buildAppBar(ThadamColors colors) => HomeAppBar(
    actions: colors.minimal
        ? [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(
                child: ThadamIconToggle(
                  first: (LucideIcons.tv, 'Anime'),
                  second: (LucideIcons.book_open, 'Manga'),
                  firstSelected: _activeType == _HomeMediaType.anime,
                  onChanged: (anime) {
                    final next = anime
                        ? _HomeMediaType.anime
                        : _HomeMediaType.manga;
                    if (next == _activeType) return;
                    setState(() => _activeType = next);
                    _load();
                  },
                ),
              ),
            ),
          ]
        : [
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
  );

  void _openMedia(MediaItem item) => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => MediaDetailScreen(mediaId: item.id, initialItem: item),
    ),
  );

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

class HomeSeasonCards extends StatelessWidget {
  final String mediaType;

  const HomeSeasonCards({super.key, required this.mediaType, this.onSelect});
  final void Function(String season, int year)? onSelect;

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
      height: context.thadamColors.minimal
          ? 26 + MediaQuery.textScalerOf(context).scale(18)
          : 46 + MediaQuery.textScalerOf(context).scale(30),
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
              if (onSelect != null) {
                onSelect!(card.season, card.year);
                return;
              }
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
    if (colors.minimal) {
      return Semantics(
        button: true,
        selected: isCurrent,
        child: InkWell(
          onTap: onTap,
          child: Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: isCurrent ? colors.accent : Colors.transparent,
                  width: 2,
                ),
              ),
            ),
            child: Text(
              '$title ${subtitle.split(' · ').first}',
              style: AppTypography.sans(
                color: isCurrent ? colors.accent : colors.textMuted,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      );
    }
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
