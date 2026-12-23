import 'package:flutter/material.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/theme/app_typography.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:thadam/core/widgets/design/thadam_media_image.dart';
import 'package:thadam/core/widgets/design/thadam_spinner.dart';

class EntryEditorSheet extends StatelessWidget {
  const EntryEditorSheet({
    super.key,
    required this.title,
    required this.coverUrl,
    required this.isAdult,
    required this.total,
    required this.media,
    required this.saving,
    required this.editing,
    required this.onSave,
    required this.body,
    this.error,
    this.onDelete,
    this.isAnime = false,
  });
  final String title, coverUrl, media;
  final bool? isAdult;
  final bool saving, editing, isAnime;
  final num? total;
  final VoidCallback onSave;
  final VoidCallback? onDelete;
  final Widget body;
  final String? error;
  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return PopScope(
      canPop: !saving,
      child: Padding(
        padding: EdgeInsets.only(bottom: keyboard),
        child: Material(
          color: colors.background,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.border,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 8, 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        !editing ? 'Add to list' : 'Update entry',
                        style: AppTypography.display(
                          color: colors.text,
                          fontSize: 22,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close entry editor',
                      onPressed: saving ? null : () => Navigator.pop(context),
                      icon: const Icon(LucideIcons.x),
                    ),
                  ],
                ),
              ),
              if (keyboard == 0)
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
                  child: Row(
                    children: [
                      if (!colors.minimal) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: SizedBox(
                            width: 40,
                            height: 56,
                            child: coverUrl.isEmpty
                                ? ColoredBox(color: colors.surface)
                                : ThadamMediaImage(
                                    isAdult: isAdult,
                                    imageUrl: coverUrl,
                                    fit: BoxFit.cover,
                                  ),
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.sans(
                                color: colors.minimal
                                    ? colors.accent
                                    : colors.text,
                                fontSize: colors.minimal ? 18 : 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              total == null
                                  ? media
                                  : '$media / $total ${isAnime ? 'episodes' : 'chapters'}',
                              style: AppTypography.sans(
                                color: colors.textMuted,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              Divider(height: 1, color: colors.border),
              Expanded(
                child: IgnorePointer(ignoring: saving, child: body),
              ),
              Divider(height: 1, color: colors.border),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
                  child: Text(error!, style: TextStyle(color: colors.error)),
                ),
              SafeArea(
                top: false,
                minimum: const EdgeInsets.fromLTRB(18, 10, 18, 10),
                child: Row(
                  children: [
                    if (onDelete != null) ...[
                      if (colors.minimal)
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: colors.error,
                              side: BorderSide(color: colors.error),
                              minimumSize: const Size(0, 46),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                            onPressed: saving ? null : onDelete,
                            child: const Text('Remove'),
                          ),
                        )
                      else
                        IconButton.outlined(
                          tooltip: 'Remove list entry',
                          color: colors.error,
                          onPressed: saving ? null : onDelete,
                          icon: const Icon(LucideIcons.trash, size: 20),
                        ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 46),
                        ),
                        onPressed: saving ? null : onSave,
                        icon: saving
                            ? const ThadamSpinner(size: 16, strokeWidth: 2)
                            : const Icon(LucideIcons.check, size: 18),
                        label: Text(
                          colors.minimal
                              ? 'Save'
                              : !editing
                              ? 'Save to list'
                              : 'Save changes',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Widget entryStatusButton(
  ThadamColors colors,
  String label,
  IconData icon,
  Color tint,
  bool selected,
  VoidCallback onPressed,
) {
  if (colors.minimal) {
    return Semantics(
      selected: selected,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          animationDuration: Duration.zero,
          backgroundColor: Colors.transparent,
          side: BorderSide(
            color: selected ? colors.accent : colors.border,
            width: selected ? 1.5 : 1,
          ),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          foregroundColor: selected ? colors.accent : colors.text,
          minimumSize: const Size(0, 46),
          padding: const EdgeInsets.symmetric(horizontal: 6),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontWeight: selected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }
  return Semantics(
    selected: selected,
    child: OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: selected ? tint : colors.text,
        textStyle: AppTypography.sans(
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
        backgroundColor: selected
            ? tint.withValues(alpha: .17)
            : Colors.transparent,
        side: BorderSide(color: selected ? tint : colors.border),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        minimumSize: const Size(0, 46),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: selected ? tint : colors.textMuted),
          const SizedBox(width: 8),
          Flexible(child: Text(label)),
        ],
      ),
    ),
  );
}

Widget entryRatingPanel(BuildContext context, Widget child) {
  final colors = context.thadamColors;
  if (!colors.minimal) return entryPanel(context, child);
  return Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
    decoration: BoxDecoration(
      border: Border.all(color: colors.border),
      borderRadius: BorderRadius.circular(8),
    ),
    child: child,
  );
}

ShapeBorder? entryDateShape(BuildContext context) {
  final colors = context.thadamColors;
  return colors.minimal
      ? RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: colors.border),
        )
      : null;
}

Widget entryPanel(BuildContext context, Widget child) {
  final colors = context.thadamColors;
  if (colors.minimal) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: child,
    );
  }
  return Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: colors.surface,
      border: Border.all(color: colors.border),
      borderRadius: BorderRadius.circular(14),
    ),
    child: child,
  );
}

Widget entryProgress(
  BuildContext context,
  num value,
  num? total,
  ValueChanged<num> onChange,
  Color color, {
  VoidCallback? onMax,
  VoidCallback? onEdit,
  int maximum = 1 << 31,
}) {
  final colors = context.thadamColors;
  final knownTotal = total != null && total > 0;
  final limit = knownTotal
      ? (total >= value ? total : value).clamp(0, maximum)
      : maximum;
  void adjust(int step) => onChange((value + step).clamp(0, limit));
  ButtonStyle buttonStyle(OutlinedBorder shape, Size size) =>
      OutlinedButton.styleFrom(
        shape: shape,
        minimumSize: size,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        textStyle: AppTypography.sans(
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
        foregroundColor: colors.text,
        disabledForegroundColor: colors.textMuted.withValues(alpha: .55),
      ).copyWith(
        side: WidgetStateProperty.resolveWith(
          (states) => BorderSide(
            color: states.contains(WidgetState.disabled)
                ? colors.border.withValues(alpha: .48)
                : colors.border,
          ),
        ),
      );
  final rounded = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(8),
  );
  final stepStyle = buttonStyle(rounded, Size(0, colors.minimal ? 34 : 42));
  final unitStyle = buttonStyle(
    colors.minimal ? rounded : const CircleBorder(),
    Size.square(colors.minimal ? 40 : 46),
  );

  Widget stepButton(int step) => Expanded(
    child: OutlinedButton(
      style: stepStyle,
      onPressed: (step < 0 ? value > 0 : value < limit)
          ? () => adjust(step)
          : null,
      child: Text(step > 0 ? '+$step' : '$step'),
    ),
  );

  Widget unitButton(int step, String label, IconData icon) => Tooltip(
    message: label,
    child: OutlinedButton(
      style: unitStyle,
      onPressed: (step < 0 ? value > 0 : value < limit)
          ? () => adjust(step)
          : null,
      child: Icon(icon, size: 20),
    ),
  );

  return entryPanel(
    context,
    Column(
      children: [
        Row(
          children: [
            stepButton(-10),
            const SizedBox(width: 6),
            stepButton(-5),
            const Spacer(),
            stepButton(5),
            const SizedBox(width: 6),
            stepButton(10),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            unitButton(-1, 'Decrease progress', LucideIcons.minus),
            Expanded(
              child: Column(
                children: [
                  InkWell(
                    onTap: onEdit,
                    child: Text(
                      knownTotal ? '$value / $total' : '$value',
                      textAlign: TextAlign.center,
                      style: AppTypography.display(
                        color: colors.text,
                        fontSize: colors.minimal ? 20 : 26,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (knownTotal)
                    OutlinedButton(
                      style: buttonStyle(rounded, const Size(48, 32)),
                      onPressed: onMax ?? () => onChange(total),
                      child: const Text('Max'),
                    ),
                ],
              ),
            ),
            unitButton(1, 'Increase progress', LucideIcons.plus),
          ],
        ),
        if (knownTotal && !colors.minimal) ...[
          const SizedBox(height: 12),
          LinearProgressIndicator(
            minHeight: 4,
            borderRadius: BorderRadius.circular(6),
            value: (value / total).clamp(0.0, 1.0),
            color: color,
          ),
        ],
      ],
    ),
  );
}
