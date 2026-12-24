import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:thadam/core/di/service_locator.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/core/widgets/design/thadam_spinner.dart';
import 'package:thadam/features/profile/models/user_profile.dart';
import 'package:thadam/features/profile/services/user_service.dart';
import 'package:thadam/features/profile/widgets/profile_statistics.dart';

class AniListStatistics extends StatefulWidget {
  const AniListStatistics({
    super.key,
    required this.profile,
    required this.anime,
  });
  final UserProfile profile;
  final bool anime;

  @override
  State<AniListStatistics> createState() => _AniListStatisticsState();
}

class _AniListStatisticsState extends State<AniListStatistics>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  late Future<LibraryStatistics> _data = _load();

  Future<LibraryStatistics> _load() async {
    final entries = await getIt<UserService>().statisticsEntries(
      widget.profile.id,
      anime: widget.anime,
    );
    final stats = LibraryStatistics();
    for (final entry in entries) {
      final media = entry['media'];
      if (!SettingsManager().allowsMedia(media?['isAdult'])) continue;
      final format = media?['format'] as String?;
      stats.add(
        status: entry['status'] ?? 'Unknown',
        group: switch (format) {
          'TV_SHORT' => 'TV short',
          'ONE_SHOT' => 'One-shot',
          'MOVIE' => 'Movie',
          'SPECIAL' => 'Special',
          'MUSIC' => 'Music',
          'MANGA' => 'Manga',
          'NOVEL' => 'Novel',
          _ => format ?? 'Unknown',
        },
        score: entry['score'] ?? 0,
        progress: entry['progress'] ?? 0,
        volumes: entry['progressVolumes'] ?? 0,
      );
    }
    return stats;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final anime = widget.anime;
    return FutureBuilder<LibraryStatistics>(
      future: _data,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: OutlinedButton.icon(
              onPressed: () => setState(() => _data = _load()),
              icon: const Icon(LucideIcons.refresh_cw),
              label: const Text('Retry statistics'),
            ),
          );
        }
        if (!snapshot.hasData) return const Center(child: ThadamSpinner());
        final stats = snapshot.requireData;
        return LibraryBreakdown(
          data: stats,
          icon: anime ? LucideIcons.film : LucideIcons.book_open,
          reading: !anime,
          watchMinutes: anime && stats.total == widget.profile.animeCount
              ? widget.profile.minutesWatched
              : null,
          labels: {
            'CURRENT': anime ? 'Watching' : 'Reading',
            'PLANNING': 'Planned',
            'COMPLETED': 'Completed',
            'PAUSED': 'Paused',
            'DROPPED': 'Dropped',
            'REPEATING': anime ? 'Rewatching' : 'Rereading',
          },
        );
      },
    );
  }
}
