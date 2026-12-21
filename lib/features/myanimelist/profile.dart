part of 'shell.dart';

class _Profile extends StatefulWidget {
  const _Profile(this.showList);
  final ValueChanged<bool> showList;
  @override
  State<_Profile> createState() => _ProfileState();
}

class _ProfileState extends State<_Profile> {
  Json? user;
  List<Json> anime = [], manga = [];
  Object? error;
  bool loading = false;
  int version = 0;
  bool hasLists = false;

  @override
  void initState() {
    super.initState();
    malClient.changes.addListener(changed);
    if (malClient.connected) load();
  }

  void changed() {
    if (malClient.connected) load();
  }

  @override
  void dispose() {
    malClient.changes.removeListener(changed);
    super.dispose();
  }

  Future<void> load({bool refresh = false}) async {
    final request = ++version;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final identity = await malClient.user(refresh: refresh);
      if (!mounted || version != request) return;
      setState(() => user = identity);
      final result = await (
        malClient.library(true, refresh: refresh),
        malClient.library(false, refresh: refresh),
      ).wait;
      if (!mounted || version != request) return;
      anime = result.$1;
      manga = result.$2;
      hasLists = true;
    } catch (e) {
      if (request == version) error = e;
    } finally {
      if (mounted && version == request) setState(() => loading = false);
    }
  }

  String? _joined(BuildContext context, String? date) {
    final joined = DateTime.tryParse(date ?? '');
    return joined == null
        ? null
        : 'Joined ${MaterialLocalizations.of(context).formatMonthYear(joined)}';
  }

  Widget summary(List<Json> entries, bool isAnime) {
    final scores = <int>[];
    int progress = 0, volumes = 0, count = 0;
    for (final row in entries) {
      if (!SettingsManager().allowsMedia(_item(row['node'], isAnime).isAdult)) {
        continue;
      }
      count++;
      final entry = object(row['list_status']);
      progress += _progress(entry, isAnime);
      volumes += (entry['num_volumes_read'] as int? ?? 0);
      final score = entry['score'] as int? ?? 0;
      if (score > 0) scores.add(score);
    }
    final mean = scores.isEmpty
        ? null
        : scores.reduce((a, b) => a + b) / scores.length;
    final deviation = mean == null
        ? null
        : math.sqrt(
            scores.fold<double>(0, (sum, n) => sum + (n - mean) * (n - mean)) /
                scores.length,
          );
    final format = MaterialLocalizations.of(context).formatDecimal;
    return ProfileMediaSummaryCard(
      title: isAnime ? 'Anime' : 'Manga',
      icon: isAnime ? LucideIcons.film : LucideIcons.book_open,
      count: count,
      mean: mean == null ? null : mean * 10,
      metrics: [
        (isAnime ? 'Episodes' : 'Chapters', format(progress)),
        if (isAnime)
          (
            'Watch time',
            "${user?['anime_statistics']?['num_days_watched'] ?? '—'} d",
          )
        else
          ('Volumes', format(volumes)),
        ('Std. dev.', deviation?.toStringAsFixed(1) ?? '—'),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => ProfileLayout(
    provider: AppServiceProvider.myanimelist,
    connected: malClient.connected,
    loading: loading,
    onRefresh: () async {
      if (malClient.connected) await load(refresh: true);
    },
    children: [
      if (error != null) _retry(error, () => load(refresh: true)),
      if (user != null && malClient.connected) ...[
        ProfileIdentity(
          provider: 'MyAnimeList',
          name: user!['name'],
          avatarUrl: user!['picture'],
          handle: _joined(context, user!['joined_at']),
        ),
        const SizedBox(height: 16),
        ProfileShortcutGrid.actions(
          actions: [
            (
              LucideIcons.film,
              'Anime list',
              'Watching progress',
              () => widget.showList(true),
            ),
            (
              LucideIcons.book_open,
              'Manga list',
              'Reading progress',
              () => widget.showList(false),
            ),
            (
              LucideIcons.activity,
              'Activity',
              'Recent list updates',
              () => _open(context, _Recent(user!, anime, manga)),
            ),
            (
              LucideIcons.newspaper,
              'News',
              'Anime & manga news',
              () => _open(context, const EditorialScreen()),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
          child: Column(
            children: [
              if (hasLists) ...[
                summary(anime, true),
                const SizedBox(height: 12),
                summary(manga, false),
                const SizedBox(height: 20),
                ProfileStatCard(
                  label: 'STATISTICS',
                  icon: LucideIcons.chart_column,
                  value: 'Anime & Manga',
                  valueFontSize: 16,
                  onTap: () => _open(context, _Statistics(anime, manga, user!)),
                ),
              ],
            ],
          ),
        ),
      ],
      if (!malClient.connected)
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 20),
          leading: const Icon(LucideIcons.newspaper),
          title: const Text('News & Articles'),
          trailing: const Icon(LucideIcons.chevron_right),
          onTap: () => _open(context, const EditorialScreen()),
        ),
    ],
  );
}

class _Recent extends StatelessWidget {
  const _Recent(this.user, this.anime, this.manga);
  final Json user;
  final List<Json> anime, manga;
  @override
  Widget build(BuildContext context) {
    final updates = <(DateTime, MediaItem, Json)>[];
    for (final (isAnime, list) in [(true, anime), (false, manga)]) {
      for (final row in list) {
        final entry = object(row['list_status']);
        final time = DateTime.tryParse(entry['updated_at'] ?? '')?.toLocal();
        if (time == null) continue;
        final item = _item(row['node'], isAnime);
        if (SettingsManager().allowsMedia(item.isAdult)) {
          updates.add((time, item, entry));
        }
      }
    }
    updates.sort((a, b) => b.$1.compareTo(a.$1));
    return Scaffold(
      backgroundColor: context.thadamColors.background,
      appBar: _bar(context, 'Recent list updates'),
      body: updates.isEmpty
          ? const Center(child: Text('No recent updates'))
          : ListView.separated(
              padding: _padding,
              itemCount: updates.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, i) {
                final (time, item, entry) = updates[i];
                final anime = item.type == 'ANIME';
                final state = _status(entry, anime);
                return ActivitySurface(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 10,
                    children: [
                      ActivityHeader(
                        name: user['name'],
                        avatar: user['picture'],
                        createdAt: time,
                      ),
                      ActivityStatusBand(
                        color: context.thadamColors.forStatus(state),
                        child: Text(
                          "${_states(anime)[state]} · ${anime ? 'EP' : 'CH'} ${_progress(entry, anime)}",
                        ),
                      ),
                      ActivityMediaTile(
                        media: item,
                        onTap: () => _details(context, item),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
