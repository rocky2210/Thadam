import 'package:thadam/core/di/service_locator.dart';
import 'package:thadam/core/motion/app_motion.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/theme/app_typography.dart';
import 'package:thadam/core/widgets/design/thadam_spinner.dart';
import 'package:thadam/features/browse/widgets/browse_media_card.dart';
import 'package:thadam/features/detail/screens/media_detail_screen.dart';
import 'package:thadam/features/detail/widgets/entity_details.dart';
import 'package:thadam/features/home/models/home_models.dart';
import 'package:thadam/features/profile/models/profile_favorites.dart';
import 'package:thadam/features/profile/models/user_profile.dart';
import 'package:thadam/features/profile/services/user_service.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

class ProfileFavoritesSection extends StatefulWidget {
  const ProfileFavoritesSection({super.key, required this.profile});

  final UserProfile profile;

  @override
  State<ProfileFavoritesSection> createState() =>
      _ProfileFavoritesSectionState();
}

class _ProfileFavoritesSectionState extends State<ProfileFavoritesSection>
    with AutomaticKeepAliveClientMixin<ProfileFavoritesSection> {
  final _pages = <ProfileFavoriteCategory, int>{};
  final _sections = <ProfileFavoriteCategory, ProfileFavoritesPage>{};
  final _loading = <ProfileFavoriteCategory>{};
  final _failed = <ProfileFavoriteCategory>{};
  ProfileFavoriteCategory _selected = ProfileFavoriteCategory.anime;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _selected = ProfileFavoriteCategory.values.firstWhere(
      (category) => _visibleItems(_data(category)).isNotEmpty,
      orElse: () => ProfileFavoriteCategory.anime,
    );
    _loadRemaining(_selected);
  }

  @override
  void didUpdateWidget(ProfileFavoritesSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.profile, widget.profile)) return;
    _pages.clear();
    _sections.clear();
    _loading.clear();
    _failed.clear();
    _loadRemaining(_selected);
  }

  ProfileFavoritesPage _data(ProfileFavoriteCategory category) =>
      _sections[category] ??
      widget.profile.favorites[category] ??
      const ProfileFavoritesPage();

  Iterable<ProfileFavorite> _visibleItems(ProfileFavoritesPage page) =>
      page.items.where((favorite) {
        final media = favorite.media;
        return media == null || SettingsManager().allowsMedia(media.isAdult);
      });

  Future<void> _loadRemaining(ProfileFavoriteCategory category) async {
    if (_loading.contains(category) || !_data(category).hasMore) return;
    final profile = widget.profile;
    setState(() {
      _loading.add(category);
      _failed.remove(category);
    });
    try {
      final service = getIt<UserService>();
      while (_selected == category && _data(category).hasMore) {
        final page = (_pages[category] ?? 1) + 1;
        final result = await service.fetchFavorites(profile.id, category, page);
        if (!mounted || !identical(widget.profile, profile)) return;
        setState(() {
          final merged = {
            for (final item in _data(category).items) item.id: item,
            for (final item in result.items) item.id: item,
          };
          _sections[category] = ProfileFavoritesPage(
            items: merged.values.toList(growable: false),
            hasMore: result.hasMore,
          );
          _pages[category] = page;
        });
      }
    } catch (_) {
      if (!mounted || !identical(widget.profile, profile)) return;
      setState(() => _failed.add(category));
    } finally {
      if (mounted && identical(widget.profile, profile)) {
        setState(() => _loading.remove(category));
      }
    }
  }

  static IconData _icon(ProfileFavoriteCategory category) => switch (category) {
    ProfileFavoriteCategory.anime => LucideIcons.film,
    ProfileFavoriteCategory.manga => LucideIcons.book_open,
    ProfileFavoriteCategory.characters => LucideIcons.user,
    ProfileFavoriteCategory.staff => LucideIcons.users,
    ProfileFavoriteCategory.studios => LucideIcons.building,
  };

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ListenableBuilder(
      listenable: SettingsManager(),
      builder: (context, _) => _buildFavorites(context),
    );
  }

  Widget _buildFavorites(BuildContext context) {
    final colors = context.thadamColors;
    final selected = _selected;
    final data = _data(selected);
    final items = _visibleItems(data).toList(growable: false);
    final studios = selected == ProfileFavoriteCategory.studios;
    const posterWidth = 104.0;
    final titleHeight = BrowseMediaCard.titleHeight(context);
    final animate = !MediaQuery.disableAnimationsOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Favorites',
          style: AppTypography.sans(
            color: colors.text,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final category in ProfileFavoriteCategory.values)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: ChoiceChip(
                    avatar: Icon(
                      _icon(category),
                      size: 15,
                      color: selected == category ? colors.onAccent : null,
                    ),
                    label: Text(category.label),
                    selected: selected == category,
                    showCheckmark: false,
                    onSelected: (_) {
                      if (_selected == category) return;
                      setState(() => _selected = category);
                      _loadRemaining(category);
                    },
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (items.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'No favorites to show in this category.',
              style: TextStyle(color: colors.textMuted),
            ),
          )
        else
          SizedBox(
            height: studios
                ? titleHeight + 48
                : posterWidth / BrowseMediaCard.posterRatio +
                      BrowseMediaCard.titleGap +
                      titleHeight,
            child: ListView.separated(
              key: ValueKey(selected),
              scrollDirection: Axis.horizontal,
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final favorite = items[index];
                final media = favorite.media;
                final card = media == null
                    ? _entityCard(context, favorite, selected)
                    : BrowseMediaCard(
                        item: media,
                        onTap: () => _openWork(context, media),
                      );
                return SizedBox(
                  width: studios ? 132 : posterWidth,
                  child: animate
                      ? ThadamEntrance(
                          index: index,
                          axis: Axis.horizontal,
                          child: card,
                        )
                      : card,
                );
              },
            ),
          ),
        if (_loading.contains(selected))
          const Padding(
            padding: EdgeInsets.all(12),
            child: ThadamSpinner(size: 18),
          )
        else if (_failed.contains(selected))
          TextButton(
            onPressed: () => _loadRemaining(selected),
            child: const Text('Retry favorites'),
          ),
      ],
    );
  }

  Widget _entityCard(
    BuildContext context,
    ProfileFavorite favorite,
    ProfileFavoriteCategory category,
  ) {
    final colors = context.thadamColors;
    final name = favorite.name ?? 'Unknown';
    final studios = category == ProfileFavoriteCategory.studios;
    final icon = Icon(_icon(category), color: colors.accent, size: 22);
    final caption = Text(name, maxLines: 2, overflow: TextOverflow.ellipsis);
    final image = favorite.image;
    return Material(
      color: studios && !colors.minimal ? colors.surface : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: studios && !colors.minimal
            ? BorderSide(color: colors.border)
            : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => EntityDetails.open(
          context,
          favorite.id,
          category.entityKind!,
          fullPage: true,
          onOpenWork: _openWork,
        ),
        child: studios
            ? Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [icon, const SizedBox(height: 6), caption],
                ),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: ColoredBox(
                        color: colors.surfaceRaised,
                        child: image == null || image.isEmpty
                            ? Center(child: icon)
                            : CachedNetworkImage(
                                imageUrl: image,
                                fit: BoxFit.cover,
                                memCacheWidth: 320,
                                errorWidget: (_, _, _) => Center(child: icon),
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(height: BrowseMediaCard.titleGap),
                  SizedBox(
                    height: BrowseMediaCard.titleHeight(context),
                    child: DefaultTextStyle.merge(
                      style: Theme.of(context).textTheme.bodySmall,
                      child: caption,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  static void _openWork(BuildContext context, MediaItem media) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            MediaDetailScreen(mediaId: media.id, initialItem: media),
      ),
    );
  }
}
