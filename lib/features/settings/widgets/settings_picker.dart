import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:thadam/core/theme/thadam_colors.dart';

Future<void> showSettingsPicker<T>(
  BuildContext context, {
  required String title,
  required T selected,
  required List<T> options,
  required String Function(T) label,
  required Future<void> Function(T) select,
  Widget Function(T)? preview,
  bool fontPreview = false,
}) async {
  final value = await showModalBottomSheet<T>(
    context: context,
    sheetAnimationStyle: context.thadamAnimationStyle,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (sheetContext) {
      final colors = sheetContext.thadamColors;
      return ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheetContext).height * .75,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: Theme.of(sheetContext).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(sheetContext),
                    icon: const Icon(LucideIcons.x, size: 20),
                  ),
                ],
              ),
            ),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                itemCount: options.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (_, index) {
                  final option = options[index];
                  final active = option == selected;
                  TextStyle style = TextStyle(color: colors.text, fontSize: 15);
                  if (fontPreview) {
                    final family = label(option);
                    if (family == 'Google Sans') {
                      style = style.copyWith(fontFamily: family);
                    } else {
                      try {
                        style = GoogleFonts.getFont(family, textStyle: style);
                      } catch (_) {}
                    }
                  }
                  return Material(
                    color: colors.minimal
                        ? Colors.transparent
                        : active
                        ? colors.accent.withValues(alpha: .12)
                        : colors.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        colors.minimal ? 8 : 12,
                      ),
                      side: colors.minimal && !active
                          ? BorderSide.none
                          : BorderSide(
                              color: active ? colors.accent : colors.border,
                            ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      leading: preview?.call(option),
                      title: Text(label(option), style: style),
                      trailing: Container(
                        width: 20,
                        height: 20,
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: active ? colors.accent : colors.textMuted,
                            width: 1.5,
                          ),
                        ),
                        child: active
                            ? DecoratedBox(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: colors.accent,
                                ),
                              )
                            : null,
                      ),
                      selected: active,
                      onTap: () => Navigator.pop(sheetContext, option),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      );
    },
  );
  if (value != null) await select(value);
}
