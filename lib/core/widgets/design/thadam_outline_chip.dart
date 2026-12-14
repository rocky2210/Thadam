import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/theme/app_typography.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

class ThadamOutlineChip extends StatelessWidget {
  static const minHeight = 32.0;

  const ThadamOutlineChip({
    super.key,
    required this.label,
    this.onTap,
    this.selected,
    this.tint,
    this.icon,
    this.compact = false,
    this.vibrant = false,
  });

  final String label;
  final VoidCallback? onTap;
  final bool? selected;
  final Color? tint;
  final IconData? icon;
  final bool compact;
  final bool vibrant;

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    final isSelected = selected == true;
    final accent = tint ?? colors.accent;
    final foreground = switch ((vibrant, isSelected)) {
      (true, true) => colors.selectedControlInk(accent),
      (false, true) when tint == null => colors.onAccent,
      _ => colors.text,
    };
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(8),
      side: BorderSide(
        color: isSelected
            ? accent
            : (tint ?? colors.text).withValues(alpha: tint == null ? .29 : .45),
      ),
    );
    final leading = isSelected && !vibrant ? LucideIcons.check : icon;
    final background = isSelected && vibrant
        ? colors.selectedControlFill(accent)
        : tint != null
        ? tint!.withValues(alpha: isSelected ? .30 : .15)
        : isSelected
        ? accent
        : Colors.transparent;

    return Semantics(
      button: onTap != null,
      selected: selected,
      child: Material(
        color: background,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: BoxConstraints(minHeight: compact ? 28 : minHeight),
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 11 : 16,
              vertical: compact ? 4 : 6,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (leading != null) ...[
                  Icon(leading, size: compact ? 13 : 15, color: foreground),
                  const SizedBox(width: 6),
                ],
                Flexible(
                  child: Text(
                    label,
                    style: AppTypography.sans(
                      color: isSelected || tint != null
                          ? foreground
                          : colors.textMuted,
                      fontSize: compact ? 12 : 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
