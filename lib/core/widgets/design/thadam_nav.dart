import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/motion/app_motion.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/core/settings/settings_enums.dart';

IconData navigationPageIcon(AppStartPage page) => switch (page) {
  AppStartPage.home => LucideIcons.house,
  AppStartPage.list => LucideIcons.bookmark,
  AppStartPage.calendar => LucideIcons.calendar,
  AppStartPage.browse => LucideIcons.compass,
  AppStartPage.profile => LucideIcons.user,
};

class _ThadamNavItem extends StatelessWidget {
  final AppStartPage page;
  final bool selected;
  final VoidCallback onTap;
  final bool expand;

  const _ThadamNavItem({
    required this.page,
    required this.selected,
    required this.onTap,
    this.expand = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;

    Widget child = colors.minimal
        ? SizedBox.square(
            dimension: 48,
            child: Icon(
              navigationPageIcon(page),
              size: 22,
              color: selected ? colors.accent : colors.textMuted,
            ),
          )
        : AnimatedContainer(
            duration: AppMotion.base,
            curve: AppMotion.overshoot,
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: selected ? colors.accent : Colors.transparent,
              shape: BoxShape.circle,
            ),
            child: Icon(
              navigationPageIcon(page),
              size: 20,
              color: selected ? colors.onAccent : colors.textMuted,
            ),
          );

    if (expand) {
      child = Center(child: child);
    }

    return Semantics(
      button: true,
      selected: selected,
      label: page.label,
      child: Padding(
        padding: expand
            ? const EdgeInsets.symmetric(horizontal: 1.0)
            : EdgeInsets.zero,
        child: Tooltip(
          message: page.label,
          child: InkResponse(
            onTap: onTap,
            splashColor: Colors.transparent,
            highlightColor: Colors.transparent,
            hoverColor: Colors.transparent,
            splashFactory: NoSplash.splashFactory,
            containedInkWell: expand,
            radius: expand ? null : 28,
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Floating icon-only bottom navigation bar with an accent disc on the active destination.
class ThadamBottomNav extends StatelessWidget {
  final AppStartPage selectedPage;
  final List<AppStartPage> pageOrder;
  final ValueChanged<AppStartPage> onDestinationSelected;
  final bool floating;

  const ThadamBottomNav({
    super.key,
    required this.selectedPage,
    required this.pageOrder,
    required this.onDestinationSelected,
    this.floating = true,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;

    final row = Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        for (final page in pageOrder)
          Expanded(
            key: ValueKey(page),
            child: _ThadamNavItem(
              page: page,
              selected: page == selectedPage,
              onTap: () => onDestinationSelected(page),
              expand: true,
            ),
          ),
      ],
    );

    if (!floating) {
      return Material(
        color: colors.minimal ? colors.surface : colors.background,
        child: SafeArea(
          top: false,
          child: SizedBox(height: colors.minimal ? 56 : 64, child: row),
        ),
      );
    }

    return SafeArea(
      top: false,
      maintainBottomViewPadding: true,
      child: Center(
        heightFactor: 1.0,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Padding(
            padding: const EdgeInsets.only(
              left: 20,
              right: 20,
              bottom: 12,
              top: 6,
            ),
            child: Container(
              height: 64,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(32),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.35),
                    blurRadius: 20,
                    offset: const Offset(0, 6),
                    spreadRadius: -2,
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(32),
                child: BackdropFilter(
                  enabled: selectedPage != AppStartPage.browse,
                  filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                  child: Container(
                    decoration: BoxDecoration(
                      color: colors.surface.withValues(alpha: 0.88),
                      borderRadius: BorderRadius.circular(32),
                      border: Border.all(
                        color: colors.border.withValues(alpha: 0.6),
                        width: 1,
                      ),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: row,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

extension ThadamNavPadding on BuildContext {
  /// When navigation is floating, [Scaffold.extendBody] causes the scrollable body
  /// to extend behind the floating bar. This returns the bottom inset required to
  /// ensure the last item in a list or grid is fully visible above the floating bar.
  /// When navigation is fixed (docked), standard bottom padding is returned since
  /// Scaffold stops above the fixed bar.
  double get bottomBarPadding {
    final isFloating = SettingsManager().floatingNavigation;
    if (!isFloating) return 16.0;
    final viewBottom = MediaQuery.viewPaddingOf(this).bottom;
    return 96.0 + viewBottom;
  }
}
