import 'package:flutter/material.dart';
import 'package:thadam/core/constants/app_constants.dart';
import 'package:thadam/core/theme/app_typography.dart';
import 'package:thadam/core/theme/thadam_colors.dart';

Color _scoreColor(int score) {
  if (score <= 10) return const Color(0xFFEF4444);
  if (score <= 20) return const Color(0xFFF87171);
  if (score <= 30) return const Color(0xFFFB923C);
  if (score <= 40) return const Color(0xFFF97316);
  if (score <= 50) return const Color(0xFFFBBF24);
  if (score <= 60) return const Color(0xFFFACC15);
  if (score <= 70) return const Color(0xFFA3E635);
  if (score <= 80) return const Color(0xFF34D399);
  if (score <= 90) return const Color(0xFF22D3EE);
  return const Color(0xFF818CF8);
}

Widget statCard(
  ThadamColors colors,
  IconData icon,
  String value,
  String label, {
  Color? iconColor,
}) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
    decoration: BoxDecoration(
      color: colors.surface,
      borderRadius: BorderRadius.circular(AppConstants.cardRadius),
      border: Border.all(color: colors.border),
    ),
    child: Column(
      children: [
        Icon(icon, color: iconColor ?? colors.accent, size: 19),
        const SizedBox(height: 8),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            textAlign: TextAlign.center,
            style: AppTypography.display(color: colors.text, fontSize: 22),
          ),
        ),
        Text(
          label,
          textAlign: TextAlign.center,
          style: AppTypography.sans(color: colors.textMuted, fontSize: 12),
        ),
      ],
    ),
  );
}

Widget _distributionRow(
  BuildContext context,
  ThadamColors colors,
  String label,
  int amount,
  double ratio,
  Color valueColor,
) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: AppTypography.sans(color: colors.text, fontSize: 13),
              ),
            ),
            Text(
              '${MaterialLocalizations.of(context).formatDecimal(amount)}  \u00b7  ${(ratio * 100).round()}%',
              style: AppTypography.sans(color: colors.textMuted, fontSize: 13),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: ratio.clamp(0.0, 1.0),
            minHeight: 7,
            backgroundColor: colors.surfaceRaised,
            valueColor: AlwaysStoppedAnimation(valueColor),
          ),
        ),
      ],
    ),
  );
}

Widget statCards(List<Widget> cards) => LayoutBuilder(
  builder: (context, constraints) {
    if (cards.isEmpty) return const SizedBox.shrink();
    final columns =
        constraints.maxWidth >= 270 &&
            MediaQuery.textScalerOf(context).scale(14) <= 18
        ? cards.length.clamp(1, 3)
        : 1;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final card in cards)
          SizedBox(
            width: (constraints.maxWidth - 8 * (columns - 1)) / columns,
            child: card,
          ),
      ],
    );
  },
);

Widget _section(ThadamColors colors, String title, Widget body) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    Text(title, style: AppTypography.display(color: colors.text, fontSize: 17)),
    const SizedBox(height: 12),
    body,
  ],
);

Widget scoreDistribution(
  ThadamColors colors,
  List<({int score, int amount})> scores, {
  required int scale,
}) {
  final total = scores.fold<int>(0, (sum, e) => sum + e.amount);
  final maxScoreAmount = scores.fold<int>(
    1,
    (max, e) => e.amount > max ? e.amount : max,
  );
  return _section(
    colors,
    'Score distribution',
    Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: scores.map((score) {
        final amount = score.amount;
        final scoreVal = score.score;
        final barColor = _scoreColor(scoreVal * 100 ~/ scale);
        return Expanded(
          child: Tooltip(
            message:
                '$scoreVal · $amount (${total == 0 ? "0" : (100 * amount / total).toStringAsFixed(1)}%)',
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      amount >= 1000
                          ? '${(amount / 1000).toStringAsFixed(1)}k'
                          : '$amount',
                      style: AppTypography.monoLabel(
                        color: colors.textMuted,
                        fontSize: 8,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    height: 16 + (72 * amount / maxScoreAmount),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [barColor.withValues(alpha: 0.55), barColor],
                      ),
                      borderRadius: BorderRadius.circular(6),
                      boxShadow: [
                        BoxShadow(
                          color: barColor.withValues(alpha: 0.3),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '$scoreVal',
                    style: AppTypography.sans(
                      color: barColor,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    ),
  );
}

Widget statDistribution(
  BuildContext context,
  List<({String label, int count, Color color})> rows, {
  String title = 'List status distribution',
}) {
  final colors = context.thadamColors;
  final total = rows.fold<int>(0, (sum, row) => sum + row.count);
  return _section(
    colors,
    title,
    Column(
      children: [
        for (final row in rows)
          _distributionRow(
            context,
            colors,
            row.label,
            row.count,
            total == 0 ? 0 : row.count / total,
            row.color,
          ),
      ],
    ),
  );
}
