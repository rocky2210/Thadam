import 'package:flutter/material.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/theme/app_typography.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

Widget filterSection(BuildContext context, String label, List<Widget> chips) =>
    Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppTypography.sans(
              color: context.thadamColors.textMuted,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: chips),
        ],
      ),
    );

class CatalogFilters extends StatelessWidget {
  final List<Widget> sections;
  final VoidCallback onReset, onApply;
  const CatalogFilters({
    super.key,
    required this.sections,
    required this.onReset,
    required this.onApply,
  });
  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    return Container(
      height: MediaQuery.sizeOf(context).height * .88,
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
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
            padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Filters',
                    style: AppTypography.sans(
                      color: colors.text,
                      fontSize: colors.minimal ? 20 : 24,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Close filters',
                  icon: const Icon(LucideIcons.x),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [...sections],
            ),
          ),
          Container(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: colors.border)),
            ),
            padding: const EdgeInsets.all(16),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 44),
                        shape: colors.minimal
                            ? RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(6),
                              )
                            : const StadiumBorder(),
                        side: BorderSide(
                          color: colors.text.withValues(alpha: .29),
                        ),
                      ),
                      onPressed: onReset,
                      child: const Text('Reset'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 44),
                        shape: colors.minimal
                            ? RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(6),
                              )
                            : const StadiumBorder(),
                      ),
                      onPressed: onApply,
                      child: const Text('Apply Filters'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
