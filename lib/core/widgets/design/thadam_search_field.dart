import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/theme/app_typography.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

class ThadamSearchField extends StatelessWidget {
  const ThadamSearchField({
    super.key,
    required this.hint,
    required this.onChanged,
    this.controller,
    this.focusNode,
    this.onClear,
  });

  final String hint;
  final ValueChanged<String> onChanged;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;

    OutlineInputBorder border([BorderSide side = BorderSide.none]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(colors.minimal ? 10 : 28),
          borderSide: colors.minimal && side == BorderSide.none
              ? BorderSide(color: colors.border)
              : side,
        );

    return TextField(
      controller: controller,
      focusNode: focusNode,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      style: AppTypography.sans(color: colors.text, fontSize: 14),
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: Icon(LucideIcons.search, color: colors.textMuted, size: 19),
        suffixIcon: onClear == null
            ? null
            : IconButton(
                tooltip: 'Clear search',
                onPressed: onClear,
                icon: Icon(LucideIcons.x, color: colors.textMuted, size: 17),
              ),
        filled: true,
        fillColor: colors.surface,
        border: border(),
        enabledBorder: border(),
        focusedBorder: border(BorderSide(color: colors.accent)),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 13,
        ),
      ),
    );
  }
}
