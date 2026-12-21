import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:thadam/core/constants/app_constants.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/theme/app_typography.dart';

class ProfileShortcutGrid extends StatelessWidget {
  const ProfileShortcutGrid({super.key, required this.shortcuts})
    : actions = null;
  const ProfileShortcutGrid.actions({
    super.key,
    required List<(IconData, String, String, VoidCallback)> this.actions,
  }) : shortcuts = const [];
  final List<(IconData, String, String, VoidCallback)>? actions;

  final List<(IconData, String, String, Widget)> shortcuts;

  @override
  Widget build(BuildContext context) {
    final cells =
        actions ??
        [
          for (final (icon, title, subtitle, destination) in shortcuts)
            (
              icon,
              title,
              subtitle,
              () {
                Navigator.of(
                  context,
                ).push(MaterialPageRoute<void>(builder: (_) => destination));
              },
            ),
        ];
    assert(cells.length == 4);
    Widget cell(int index) {
      final (icon, title, subtitle, onTap) = cells[index];
      return Expanded(
        child: ProfileShortcut(
          icon: icon,
          title: title,
          subtitle: subtitle,
          onTap: onTap,
        ),
      );
    }

    // Measure the tallest shortcut once for both rows, including wrapped text.
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: IntrinsicHeight(
        child: Row(
          spacing: 8,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var column = 0; column < 2; column++)
              Expanded(
                child: Column(
                  spacing: 8,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [cell(column), cell(column + 2)],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class ProfileShortcut extends StatelessWidget {
  const ProfileShortcut({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppConstants.cardRadius),
      side: BorderSide(color: colors.border, width: 0.5),
    );

    return Material(
      color: colors.surface,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          child: Row(
            children: [
              Icon(icon, color: colors.textMuted, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTypography.sans(
                        color: colors.text,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: AppTypography.sans(
                        color: colors.textMuted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                LucideIcons.chevron_right,
                color: colors.textMuted,
                size: 14,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
