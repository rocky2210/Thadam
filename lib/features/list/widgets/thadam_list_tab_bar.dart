import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/theme/app_typography.dart';

class ThadamListTabBar extends StatelessWidget implements PreferredSizeWidget {
  final TabController controller;
  final List<String> statuses;
  final Map<String, String> statusLabels;
  final Map<String, int>? counts;
  final Map<String, IconData> icons;
  final Map<String, Color> tints;
  const ThadamListTabBar({
    super.key,
    required this.controller,
    required this.statuses,
    required this.statusLabels,
    this.counts,
    this.icons = const {},
    this.tints = const {},
  });

  static const double height = 34;
  @override
  Size get preferredSize => const Size.fromHeight(height);

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    final counts = this.counts;
    if (colors.minimal) {
      final showCounts = SettingsManager().showListTabCounts;
      return SizedBox(
        height: height,
        child: TabBar(
          controller: controller,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          labelColor: colors.accent,
          unselectedLabelColor: colors.textMuted,
          labelStyle: AppTypography.sans(
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
          labelPadding: const EdgeInsets.symmetric(horizontal: 12),
          indicator: UnderlineTabIndicator(
            borderSide: BorderSide(width: 2, color: colors.accent),
          ),
          dividerColor: colors.border,
          tabs: [
            for (final status in statuses)
              Tab(
                height: height,
                text: [
                  statusLabels[status] ?? status,
                  if (showCounts && counts != null) '${counts[status] ?? 0}',
                ].join(' '),
              ),
          ],
        ),
      );
    }
    return SizedBox(
      height: height,
      child: AnimatedBuilder(
        animation: controller.animation ?? controller,
        builder: (context, _) {
          final position =
              controller.animation?.value ?? controller.index.toDouble();
          return TabBar(
            controller: controller,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            dividerColor: Colors.transparent,
            indicator: const BoxDecoration(),
            indicatorColor: Colors.transparent,
            indicatorWeight: 0,
            labelPadding: const EdgeInsets.only(right: 8),
            padding: EdgeInsets.zero,
            overlayColor: WidgetStateProperty.all(Colors.transparent),
            splashFactory: NoSplash.splashFactory,
            tabs: [
              for (var i = 0; i < statuses.length; i++)
                Builder(
                  builder: (_) {
                    final status = statuses[i];
                    final weight = (1.0 - (position - i).abs()).clamp(0.0, 1.0);
                    final color = status == 'ALL'
                        ? colors.accent
                        : tints[status] ?? colors.forStatus(status);
                    final foreground = Color.lerp(
                      colors.textMuted,
                      colors.selectedControlInk(color),
                      weight,
                    )!;
                    return SizedBox(
                      height: height,
                      child: Container(
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: Color.lerp(
                            Colors.transparent,
                            colors.selectedControlFill(color),
                            weight,
                          ),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: Color.lerp(
                              colors.textMuted.withValues(alpha: .45),
                              color,
                              weight,
                            )!,
                            width: 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              icons[status] ?? _icon(status),
                              size: 14,
                              color: foreground,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              statusLabels[status] ?? status,
                              style: AppTypography.sans(
                                color: foreground,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (counts != null &&
                                SettingsManager().showListTabCounts) ...[
                              const SizedBox(width: 7),
                              Text(
                                '${counts[status] ?? 0}',
                                style: AppTypography.sans(
                                  color: foreground.withValues(alpha: .8),
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
            ],
          );
        },
      ),
    );
  }

  IconData _icon(String status) => switch (status) {
    'CURRENT' => LucideIcons.play,
    'PLANNING' => LucideIcons.clock,
    'COMPLETED' => LucideIcons.circle_check,
    'PAUSED' => LucideIcons.pause,
    'DROPPED' => LucideIcons.x,
    'REPEATING' => LucideIcons.repeat_2,
    _ => LucideIcons.list,
  };
}
