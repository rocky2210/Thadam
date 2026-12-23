import 'package:thadam/features/browse/widgets/browse_media_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:shimmer/shimmer.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/theme/app_typography.dart';
import 'package:thadam/core/motion/app_motion.dart';
import 'package:thadam/core/constants/app_constants.dart';
import 'package:thadam/features/home/models/home_models.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/features/settings/screens/accounts_settings_screen.dart';

class HomeAppBar extends StatelessWidget {
  const HomeAppBar({super.key, required this.actions});
  final List<Widget> actions;
  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    final activeProvider = SettingsManager().activeProvider;

    if (colors.minimal) {
      return SliverAppBar(
        floating: true,
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        title: InkWell(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const AccountsSettingsScreen()),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Thadam',
                style: AppTypography.display(
                  color: colors.text,
                  fontSize: AppTypography.pageTitleSize(colors.minimal),
                ),
              ),
              Text(
                activeProvider.displayName,
                style: AppTypography.sans(
                  color: colors.textMuted,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        actions: actions,
      );
    }
    return SliverAppBar(
      floating: true,
      backgroundColor: colors.background,
      elevation: 0,
      title: const AccountPageTitle('THADAM', home: true),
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
          child: Row(children: actions),
        ),
      ],
    );
  }
}

class AccountPageTitle extends StatelessWidget {
  const AccountPageTitle(this.title, {super.key, this.home = false});

  final String title;
  final bool home;

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    final provider = SettingsManager().activeProvider.displayName;
    final size = AppTypography.pageTitleSize(colors.minimal);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          flex: 3,
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: home
                ? AppTypography.display(color: colors.accent, fontSize: size)
                : AppTypography.sans(color: colors.text, fontSize: size),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          flex: 2,
          child: Tooltip(
            message: 'Switch account · $provider',
            child: InkWell(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const AccountsSettingsScreen(),
                ),
              ),
              borderRadius: BorderRadius.circular(6),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 7,
                  vertical: 2.5,
                ),
                decoration: BoxDecoration(
                  color: colors.accent.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: colors.accent.withValues(alpha: 0.35),
                    width: 0.5,
                  ),
                ),
                child: Text(
                  provider.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.display(
                    color: colors.accent,
                    fontSize: 10,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class HomeSectionHeader extends StatelessWidget {
  final String title;
  const HomeSectionHeader(this.title, {super.key, this.onTap});
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    final label = Text(
      colors.minimal && title.isNotEmpty && title == title.toUpperCase()
          ? title[0] + title.substring(1).toLowerCase()
          : title,
      style: colors.minimal
          ? AppTypography.sans(
              color: colors.text,
              fontSize: 17,
              fontWeight: FontWeight.w600,
            )
          : AppTypography.monoLabel(color: colors.textMuted, fontSize: 11),
    );
    return SliverToBoxAdapter(
      child: ThadamTappable(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
          child: onTap == null
              ? label
              : Row(
                  children: [
                    Expanded(child: label),
                    if (colors.minimal)
                      Text(
                        'View all',
                        style: AppTypography.sans(
                          color: colors.accent,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      )
                    else
                      Icon(
                        LucideIcons.chevron_right,
                        size: 16,
                        color: colors.textMuted,
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}

class HomeMediaRail extends StatelessWidget {
  const HomeMediaRail({super.key, required this.items, required this.onTap});
  final ValueChanged<MediaItem> onTap;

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
                child: BrowseMediaCard(item: item, onTap: () => onTap(item)),
              ),
            );
          },
        ),
      ),
    );
  }
}

class HomeShimmer extends StatelessWidget {
  final ThadamColors colors;
  const HomeShimmer({super.key, required this.colors});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Shimmer.fromColors(
        enabled: !colors.minimal,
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
                itemBuilder: (_, _) => Container(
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

class HomeStackSection extends StatelessWidget {
  const HomeStackSection({
    super.key,
    required this.title,
    required this.onBrowse,
    required this.child,
  });
  final String title;
  final VoidCallback onBrowse;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: theme.titleLarge)),
              TextButton(onPressed: onBrowse, child: const Text('Browse all')),
            ],
          ),
          child,
        ],
      ),
    );
  }
}

class HomeStackGrid extends StatelessWidget {
  const HomeStackGrid({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final minWidth = 30 + MediaQuery.textScalerOf(context).scale(125);
        final width = constraints.maxWidth >= minWidth * 2 + 8
            ? (constraints.maxWidth - 8) / 2
            : constraints.maxWidth;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final stack in children) SizedBox(width: width, child: stack),
          ],
        );
      },
    );
  }
}
