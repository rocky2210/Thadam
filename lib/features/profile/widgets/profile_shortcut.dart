import 'package:flutter/material.dart';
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
    final colors = context.thadamColors;
    if (colors.minimal) {
      return Column(
        children: [
          Divider(
            indent: 16,
            endIndent: 16,
            height: 12,
            thickness: .5,
            color: colors.border,
          ),
          for (final (icon, title, _, onTap) in cells)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 20),
              minTileHeight: 48,
              minLeadingWidth: 24,
              horizontalTitleGap: 14,
              leading: Icon(icon, color: colors.textMuted, size: 21),
              title: Text(
                title,
                style: AppTypography.sans(color: colors.text, fontSize: 15),
              ),
              onTap: onTap,
            ),
          Divider(
            indent: 16,
            endIndent: 16,
            height: 12,
            thickness: .5,
            color: colors.border,
          ),
        ],
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (icon, title, subtitle, onTap) in cells)
            Expanded(
              child: ProfileShortcut(
                icon: icon,
                title: title,
                subtitle: subtitle,
                onTap: onTap,
              ),
            ),
        ],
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
    final radius = BorderRadius.circular(14);
    return Tooltip(
      message: subtitle,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Ink(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: radius,
                  border: Border.all(color: colors.border, width: 0.75),
                ),
                child: Icon(icon, color: colors.textMuted, size: 21),
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    title,
                    maxLines: 1,
                    style: AppTypography.sans(
                      color: colors.textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
