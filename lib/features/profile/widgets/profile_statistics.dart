import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:thadam/core/motion/app_motion.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/features/detail/widgets/detail_header.dart';
import 'package:thadam/features/detail/widgets/statistics_panels.dart';
import 'package:thadam/features/profile/widgets/profile_stat_card.dart';

class ProfileStatisticsLink extends StatelessWidget {
  const ProfileStatisticsLink({
    super.key,
    required this.label,
    required this.pages,
  });

  final String label;
  final Map<String, Widget> Function() pages;

  @override
  Widget build(BuildContext context) => ProfileStatCard(
    label: 'STATISTICS',
    icon: LucideIcons.chart_column,
    value: label,
    valueFontSize: 16,
    onTap: () {
      final tabs = pages();
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (context) {
            final colors = context.thadamColors;
            return DefaultTabController(
              length: tabs.length,
              animationDuration: colors.minimal
                  ? Duration.zero
                  : kTabScrollDuration,
              child: Scaffold(
                backgroundColor: colors.background,
                appBar: AppBar(title: const Text('Statistics')),
                body: tabs.length == 1
                    ? tabs.values.single
                    : Column(
                        children: [
                          detailTabBar(colors, tabs.keys.toList()),
                          Expanded(
                            child: TabBarView(children: tabs.values.toList()),
                          ),
                        ],
                      ),
              ),
            );
          },
        ),
      );
    },
  );
}

/// Providers supply scores on a ten-point scale. Only the chart rounds them.
class LibraryStatistics {
  final statuses = <String, int>{};
  final groups = <String, int>{};
  final scores = List<int>.filled(11, 0);
  int total = 0;
  num progress = 0, volumes = 0, scoreSum = 0;

  void add({
    required String status,
    required String group,
    required num score,
    required num progress,
    num volumes = 0,
  }) {
    total++;
    this.progress += progress;
    this.volumes += volumes;
    statuses[status] = (statuses[status] ?? 0) + 1;
    groups[group] = (groups[group] ?? 0) + 1;
    scoreSum += score;
    scores[score > 0 ? score.round().clamp(1, 10) : 0]++;
  }
}

class LibraryBreakdown extends StatelessWidget {
  const LibraryBreakdown({
    super.key,
    required this.data,
    required this.icon,
    required this.labels,
    this.colorKeys = const {},
    this.reading = false,
    this.movies = false,
    this.watchMinutes,
    this.groupTitle = 'Formats',
  });

  final LibraryStatistics data;
  final IconData icon;
  final Map<String, String> labels, colorKeys;
  final bool reading, movies;
  final int? watchMinutes;
  final String groupTitle;

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    final number = MaterialLocalizations.of(context).formatDecimal;
    String count(num n) =>
        n == n.truncate() ? number(n.toInt()) : n.toStringAsFixed(2);
    final rated = data.total - data.scores[0];
    final groups = data.groups.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final states = {...labels.keys, ...data.statuses.keys};
    int statusCount(String key) => data.statuses[key] ?? 0;
    int countFor(String status) => states
        .where((key) => (colorKeys[key] ?? key) == status)
        .fold<int>(0, (sum, key) => sum + statusCount(key));
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        ThadamEntrance(
          child: statCards([
            statCard(colors, icon, number(data.total), 'Titles'),
            statCard(
              colors,
              LucideIcons.star,
              rated == 0 ? '—' : (data.scoreSum / rated).toStringAsFixed(2),
              'Mean score',
              iconColor: colors.star,
            ),
            statCard(
              colors,
              reading ? LucideIcons.book : LucideIcons.play,
              count(data.progress),
              reading
                  ? 'Chapters'
                  : movies
                  ? 'Watched'
                  : 'Episodes',
            ),
            if (reading)
              statCard(
                colors,
                LucideIcons.library,
                count(data.volumes),
                'Volumes',
              )
            else if (watchMinutes != null)
              statCard(
                colors,
                LucideIcons.clock,
                '${(watchMinutes! / 1440).toStringAsFixed(1)} d',
                'Watch time',
              )
            else if (movies)
              statCard(
                colors,
                LucideIcons.clock,
                number(countFor('PLANNING')),
                'Planned',
              )
            else
              statCard(
                colors,
                LucideIcons.circle_check,
                number(countFor('COMPLETED')),
                'Completed',
              ),
            statCard(colors, LucideIcons.circle_check, number(rated), 'Rated'),
            statCard(
              colors,
              LucideIcons.circle,
              number(data.scores[0]),
              'Unrated',
              iconColor: colors.textMuted,
            ),
          ]),
        ),
        const SizedBox(height: 24),
        if (data.total == 0)
          const Center(child: Text('No titles to show'))
        else ...[
          if (rated > 0) ...[
            ThadamEntrance(
              index: 1,
              child: scoreDistribution(colors, [
                for (int i = 1; i <= 10; i++)
                  (score: i, amount: data.scores[i]),
              ], scale: 10),
            ),
            const SizedBox(height: 24),
          ],
          ThadamEntrance(
            index: 2,
            child: statDistribution(context, [
              for (final key in states)
                (
                  label: labels[key] ?? key,
                  count: statusCount(key),
                  color: colors.forStatus(colorKeys[key] ?? key),
                ),
            ]),
          ),
          const SizedBox(height: 12),
          ThadamEntrance(
            index: 3,
            child: statDistribution(context, [
              for (final group in groups)
                (label: group.key, count: group.value, color: colors.accent),
            ], title: groupTitle),
          ),
        ],
      ],
    );
  }
}
