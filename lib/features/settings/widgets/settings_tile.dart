import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/theme/app_typography.dart';
import 'package:thadam/core/motion/app_motion.dart';
import 'package:thadam/core/constants/app_constants.dart';

class SettingsGroup extends StatelessWidget {
  const SettingsGroup({
    super.key,
    required this.title,
    required this.children,
    this.inset = 16,
  });

  final String title;
  final List<Widget> children;
  final double inset;

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsSectionHeader(title, inset: inset + 4),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: inset),
          child: Material(
            color: colors.minimal ? Colors.transparent : colors.surface,
            shape: colors.minimal
                ? const RoundedRectangleBorder()
                : RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(
                      AppConstants.denseRadius,
                    ),
                    side: BorderSide(color: colors.border),
                  ),
            clipBehavior: Clip.antiAlias,
            child: _SettingsGroupScope(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (index, row) in children.indexed) ...[
                    if (index != 0)
                      Divider(
                        height: 1,
                        indent: 60,
                        endIndent: 14,
                        color: colors.border,
                      ),
                    row,
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SettingsGroupScope extends InheritedWidget {
  const _SettingsGroupScope({required super.child});

  @override
  bool updateShouldNotify(_SettingsGroupScope oldWidget) => false;
}

class SettingsTile extends StatelessWidget {
  final IconData? icon;
  final Widget? leading;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  const SettingsTile({
    super.key,
    this.icon,
    this.leading,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    final grouped =
        context.dependOnInheritedWidgetOfExactType<_SettingsGroupScope>() !=
        null;

    return ThadamTappable(
      onTap: onTap,
      child: Container(
        margin: grouped
            ? EdgeInsets.zero
            : const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        padding: colors.minimal
            ? const EdgeInsets.symmetric(horizontal: 4, vertical: 12)
            : const EdgeInsets.all(14),
        decoration: grouped || colors.minimal
            ? null
            : BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(AppConstants.denseRadius),
                border: Border.all(
                  color: colors.border.withValues(alpha: 0.5),
                  width: 0.5,
                ),
              ),
        child: Row(
          children: [
            if (leading != null) ...[
              leading!,
              const SizedBox(width: 14),
            ] else if (icon != null) ...[
              Container(
                width: colors.minimal ? 24 : 38,
                height: 38,
                decoration: colors.minimal
                    ? null
                    : BoxDecoration(
                        color: grouped
                            ? colors.surfaceRaised
                            : colors.accent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                child: Icon(
                  icon,
                  size: 17,
                  color: grouped ? colors.textMuted : colors.accent,
                ),
              ),
              const SizedBox(width: 14),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTypography.sans(
                      color: colors.text,
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: AppTypography.sans(
                        color: colors.textMuted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null)
              trailing!
            else if (onTap != null)
              Icon(
                LucideIcons.chevron_right,
                color: colors.textMuted,
                size: 17,
              ),
          ],
        ),
      ),
    );
  }
}

class SettingsSwitchTile extends StatelessWidget {
  final IconData? icon;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const SettingsSwitchTile({
    super.key,
    this.icon,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SettingsTile(
      icon: icon,
      title: title,
      subtitle: subtitle,
      trailing: Switch(value: value, onChanged: onChanged),
      onTap: () => onChanged(!value),
    );
  }
}

class SettingsSectionHeader extends StatelessWidget {
  final String title;
  final double inset;

  const SettingsSectionHeader(this.title, {super.key, this.inset = 20});

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    return Padding(
      padding: EdgeInsets.fromLTRB(inset, 20, inset, 8),
      child: Text(
        colors.minimal
            ? (title.isNotEmpty && title == title.toUpperCase()
                  ? title[0] + title.substring(1).toLowerCase()
                  : title)
            : title.toUpperCase(),
        style: colors.minimal
            ? AppTypography.sans(
                color: colors.text,
                fontWeight: FontWeight.w600,
                fontSize: 16,
              )
            : AppTypography.monoLabel(color: colors.accent, fontSize: 11),
      ),
    );
  }
}

class ActivePill extends StatelessWidget {
  const ActivePill({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: colors.accent,
        shape: const StadiumBorder(),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Text(
          'Active',
          style: AppTypography.sans(
            color: colors.onAccent,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
