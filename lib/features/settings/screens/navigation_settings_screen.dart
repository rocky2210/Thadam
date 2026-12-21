import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:thadam/core/constants/app_constants.dart';
import 'package:thadam/core/settings/settings_enums.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/core/theme/app_typography.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/widgets/design/thadam_nav.dart';
import 'package:thadam/features/settings/widgets/settings_picker.dart';
import 'package:thadam/features/settings/widgets/settings_tile.dart';

class NavigationSettingsScreen extends StatelessWidget {
  const NavigationSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    final settings = SettingsManager();

    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final mangaBaka =
            settings.activeProvider == AppServiceProvider.mangabaka;
        final pageOrder = settings.navigationOrder
            .where((page) => !mangaBaka || page != AppStartPage.calendar)
            .toList();
        final start = pageOrder.contains(settings.defaultStartPage)
            ? settings.defaultStartPage
            : AppStartPage.home;
        return Scaffold(
          backgroundColor: colors.background,
          appBar: AppBar(
            backgroundColor: colors.background,
            elevation: 0,
            title: Text(
              'NAVIGATION',
              style: AppTypography.display(color: colors.text, fontSize: 18),
            ),
          ),
          body: SafeArea(
            top: false,
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Column(
                    children: [
                      SettingsGroup(
                        title: 'Bottom navigation bar',
                        children: [
                          SettingsTile(
                            icon: LucideIcons.panel_bottom,
                            title: 'Bar style',
                            subtitle: _barStyleLabel(settings.navBarStyle),
                            onTap: () => showSettingsPicker<NavBarStyle>(
                              context,
                              title: 'Bar style',
                              selected: settings.navBarStyle,
                              options: NavBarStyle.values,
                              label: _barStyleLabel,
                              select: settings.setNavBarStyle,
                            ),
                          ),
                        ],
                      ),
                      SettingsGroup(
                        title: 'Start page & behavior',
                        children: [
                          SettingsTile(
                            icon: LucideIcons.house,
                            title: 'Start Page',
                            subtitle: start.label,
                            onTap: () => showSettingsPicker<AppStartPage>(
                              context,
                              title: 'Start Page',
                              selected: start,
                              options: AppStartPage.values
                                  .where(pageOrder.contains)
                                  .toList(),
                              label: (page) => page.label,
                              select: settings.setDefaultStartPage,
                            ),
                          ),
                          SettingsTile(
                            icon: LucideIcons.smartphone,
                            title: 'Landscape Bar Position',
                            subtitle: _positionLabel(
                              settings.landscapeNavPosition,
                            ),
                            onTap: () =>
                                showSettingsPicker<LandscapeNavPosition>(
                                  context,
                                  title: 'Landscape Bar Position',
                                  selected: settings.landscapeNavPosition,
                                  options: LandscapeNavPosition.values,
                                  label: _positionLabel,
                                  select: settings.setLandscapeNavPosition,
                                ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SliverToBoxAdapter(
                  child: SettingsSectionHeader('Page order'),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  sliver: DecoratedSliver(
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(
                        AppConstants.denseRadius,
                      ),
                      border: Border.all(color: colors.border),
                    ),
                    sliver: SliverReorderableList(
                      itemCount: pageOrder.length,
                      proxyDecorator: (child, _, _) => Material(
                        color: colors.surfaceRaised,
                        elevation: 4,
                        borderRadius: BorderRadius.circular(
                          AppConstants.denseRadius,
                        ),
                        child: child,
                      ),
                      onReorder: (oldIndex, newIndex) {
                        final index = newIndex > oldIndex
                            ? newIndex - 1
                            : newIndex;
                        if (index == oldIndex) return;
                        final reordered = [...pageOrder];
                        final page = reordered.removeAt(oldIndex);
                        reordered.insert(index, page);
                        if (mangaBaka) {
                          reordered.insert(
                            settings.navigationOrder.indexOf(
                              AppStartPage.calendar,
                            ),
                            AppStartPage.calendar,
                          );
                        }
                        settings.setNavigationOrder(reordered);
                      },
                      itemBuilder: (context, index) {
                        final page = pageOrder[index];
                        return Column(
                          key: ValueKey(page),
                          children: [
                            if (index > 0)
                              Divider(
                                height: 1,
                                indent: 60,
                                endIndent: 14,
                                color: colors.border,
                              ),
                            ListTile(
                              leading: Icon(
                                navigationPageIcon(page),
                                color: colors.textMuted,
                              ),
                              title: Text(page.label),
                              trailing: ReorderableDragStartListener(
                                index: index,
                                child: Tooltip(
                                  message: 'Drag to move ${page.label}',
                                  child: SizedBox.square(
                                    dimension: 44,
                                    child: Icon(
                                      LucideIcons.grip_vertical,
                                      color: colors.textMuted,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _barStyleLabel(NavBarStyle style) => switch (style) {
    NavBarStyle.fixed => 'Fixed',
    NavBarStyle.floating => 'Floating',
  };

  String _positionLabel(LandscapeNavPosition position) => switch (position) {
    LandscapeNavPosition.bottom => 'Bottom',
    LandscapeNavPosition.left => 'Left',
    LandscapeNavPosition.right => 'Right',
  };
}
