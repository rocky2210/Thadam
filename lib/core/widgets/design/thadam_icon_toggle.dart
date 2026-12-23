import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/motion/app_motion.dart';
import 'package:flutter/material.dart';

class ThadamIconToggle extends StatelessWidget {
  static const height = 44.0;

  const ThadamIconToggle({
    super.key,
    required this.first,
    required this.second,
    required this.firstSelected,
    required this.onChanged,
  });

  final (IconData, String) first;
  final (IconData, String) second;
  final bool firstSelected;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    return SizedBox(
      width: colors.minimal ? 96 : 88,
      height: height,
      child: Material(
        color: colors.minimal ? Colors.transparent : colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(colors.minimal ? 10 : 12),
          side: BorderSide(color: colors.border),
        ),
        clipBehavior: Clip.antiAlias,
        borderOnForeground: true,
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _segment(first, true, colors),
              _segment(second, false, colors),
            ],
          ),
        ),
      ),
    );
  }

  Widget _segment(
    (IconData, String) segment,
    bool isFirst,
    ThadamColors colors,
  ) {
    final selected = isFirst == firstSelected;
    final foreground = selected
        ? colors.selectedControlInk(colors.accent)
        : colors.textMuted;
    final radius = BorderRadius.circular(colors.minimal ? 8 : 9);
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        child: Tooltip(
          message: segment.$2,
          child: AnimatedContainer(
            duration: AppMotion.duration(AppMotion.fast),
            curve: AppMotion.enter,
            decoration: BoxDecoration(
              color: selected
                  ? colors.selectedControlFill(colors.accent)
                  : Colors.transparent,
              border: colors.minimal && selected
                  ? Border.all(color: colors.accent)
                  : null,
              borderRadius: radius,
            ),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: radius,
                onTap: () => onChanged(isFirst),
                child: Center(
                  child: Icon(
                    segment.$1,
                    size: colors.minimal ? 19 : 17,
                    color: foreground,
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
