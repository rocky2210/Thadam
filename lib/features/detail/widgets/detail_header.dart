import 'package:flutter/material.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/theme/app_typography.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:thadam/core/widgets/design/thadam_media_image.dart';

SliverPersistentHeaderDelegate detailTabs(
  ThadamColors colors,
  List<String> labels, {
  TabController? controller,
}) => _SliverTabBarDelegate(
  tabBar: detailTabBar(colors, labels, controller: controller),
  backgroundColor: colors.background,
);
TabBar detailTabBar(
  ThadamColors colors,
  List<String> labels, {
  TabController? controller,
}) => TabBar(
  controller: controller,
  isScrollable: true,
  tabAlignment: TabAlignment.start,
  dividerColor: colors.border,
  indicatorColor: colors.accent,
  indicator: null,
  indicatorSize: TabBarIndicatorSize.label,
  labelColor: colors.accent,
  unselectedLabelColor: colors.textMuted,
  labelStyle: AppTypography.sans(
    color: colors.accent,
    fontSize: 14,
    fontWeight: FontWeight.w700,
  ),
  unselectedLabelStyle: AppTypography.sans(
    color: colors.textMuted,
    fontSize: 14,
  ),
  tabs: labels.map((tab) => Tab(text: tab)).toList(),
);

Widget detailGenres(ThadamColors colors, List<(String, VoidCallback?)> genres) {
  return Wrap(
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      for (final (index, genre) in genres.indexed)
        InkWell(
          onTap: genre.$2,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Text(
              genre.$1 + (index == genres.length - 1 ? '' : '  ·  '),
              style: AppTypography.sans(color: colors.textMuted, fontSize: 14),
            ),
          ),
        ),
    ],
  );
}

Widget detailBadge(
  ThadamColors colors,
  String label,
  Color tint,
  IconData icon,
) {
  if (colors.minimal) {
    return Text(
      label,
      style: AppTypography.sans(color: colors.textMuted, fontSize: 13),
    );
  }
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(
      color: tint.withValues(alpha: .12),
      border: Border.all(color: tint.withValues(alpha: .42)),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: tint),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            label,
            style: AppTypography.sans(
              color: colors.isDark ? tint : colors.text,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );
}

Widget detailCover(
  ThadamColors colors,
  String coverUrl, {
  Object? tag,
  required bool? adult,
  bool anime = false,
}) {
  final cover = Container(
    width: colors.minimal ? 86 : 104,
    height: colors.minimal ? 124 : 148,
    padding: EdgeInsets.all(colors.minimal ? 1 : 2),
    decoration: BoxDecoration(
      color: colors.surfaceRaised,
      borderRadius: BorderRadius.circular(colors.minimal ? 7 : 16),
      border: colors.minimal
          ? Border.all(color: colors.border)
          : Border.all(color: colors.accent.withValues(alpha: .65)),
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(colors.minimal ? 6 : 13),
      child: coverUrl.isNotEmpty
          ? ThadamMediaImage(
              isAdult: adult,
              imageUrl: coverUrl,
              fit: BoxFit.cover,
              fadeInDuration: tag == null
                  ? const Duration(milliseconds: 500)
                  : Duration.zero,
            )
          : Icon(
              anime ? LucideIcons.film : LucideIcons.book_open,
              color: colors.textMuted,
            ),
    ),
  );
  return tag == null ? cover : Hero(tag: tag, child: cover);
}

Widget detailBanner(
  ThadamColors colors,
  String coverUrl, {
  String? bannerUrl,
  required bool? adult,
}) => FlexibleSpaceBar(
  background: Stack(
    fit: StackFit.expand,
    children: [
      if (bannerUrl != null)
        ThadamMediaImage(isAdult: adult, imageUrl: bannerUrl, fit: BoxFit.cover)
      else if (coverUrl.isNotEmpty)
        ThadamMediaImage(isAdult: adult, imageUrl: coverUrl, fit: BoxFit.cover)
      else
        Container(color: colors.surfaceRaised),
      // Gradient scrim
      Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Colors.black.withValues(alpha: 0.3),
              colors.background.withValues(alpha: 0.8),
              colors.background,
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
      ),
    ],
  ),
);

class _SliverTabBarDelegate extends SliverPersistentHeaderDelegate {
  final TabBar tabBar;
  final Color backgroundColor;

  const _SliverTabBarDelegate({
    required this.tabBar,
    required this.backgroundColor,
  });

  @override
  double get minExtent => tabBar.preferredSize.height + 12;

  @override
  double get maxExtent => tabBar.preferredSize.height + 12;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      color: backgroundColor,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      alignment: Alignment.centerLeft,
      child: tabBar,
    );
  }

  @override
  bool shouldRebuild(_SliverTabBarDelegate oldDelegate) {
    return tabBar != oldDelegate.tabBar ||
        backgroundColor != oldDelegate.backgroundColor;
  }
}
