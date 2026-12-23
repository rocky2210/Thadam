part of 'shell.dart';

Widget _heading(BuildContext context, String title) => Padding(
  padding: const EdgeInsets.only(top: 16, bottom: 10),
  child: Text(
    title,
    style: AppTypography.sans(
      color: context.thadamColors.text,
      fontSize: 17,
      fontWeight: FontWeight.w600,
    ),
  ),
);

Future<void> _edit(
  BuildContext context,
  TitleData t, {
  Future<_Seasons>? seasons,
}) async {
  if (!simkl.connected) return _open(context, const AccountsSettingsScreen());
  await showModalBottomSheet<void>(
    context: context,
    sheetAnimationStyle: context.thadamAnimationStyle,
    isScrollControlled: true,
    useSafeArea: true,
    isDismissible: false,
    enableDrag: false,
    backgroundColor: Colors.transparent,
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * .94,
    ),
    builder: (_) => _Editor(t, seasons, simkl.generation),
  );
}

enum _DateMode { now, release, custom }

class _Editor extends StatefulWidget {
  const _Editor(this.title, this.seasons, this.generation);
  final TitleData title;
  final Future<_Seasons>? seasons;
  final int generation;
  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  late final movie = widget.title.kind == Kind.movies;
  late Entry? entry = simkl.entry(widget.title);
  _Seasons groups = {};
  Map<EpisodeKey, Episode> episodes = {};
  bool preparing = true;
  bool failed = false;
  late final watched = <EpisodeKey>{...?entry?.watched};
  late String status = entry?.status ?? 'plantowatch';
  late int rating = entry?.rating ?? 0;
  bool statusChanged = false, ratingChanged = false;

  @override
  void initState() {
    super.initState();
    prepare();
  }

  Future<void> prepare({bool retry = false}) async {
    try {
      final parts = await (
        simkl.sync(),
        retry
            ? _seasons(widget.title)
            : widget.seasons ?? _seasons(widget.title),
      ).wait;
      if (!mounted || widget.generation != simkl.generation) return;
      setState(() {
        entry = simkl.entry(widget.title);
        if (!statusChanged) status = entry?.status ?? status;
        if (!ratingChanged) rating = entry?.rating ?? rating;
        watched
          ..clear()
          ..addAll(entry?.watched ?? {});
        groups = parts.$2;
        episodes = {
          for (final group in groups.values)
            for (final e in group) e.key: e,
        };
        if (statusChanged && status == 'completed') {
          watched.addAll(
            episodes.values.where((e) => e.available).map((e) => e.key),
          );
        }
        preparing = false;
        error = null;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          preparing = false;
          failed = true;
        });
      }
    }
  }

  bool busy = false;
  String? error;
  _DateMode mode = _DateMode.now;
  DateTime? custom;
  bool changeMovieDate = false;
  DateTime? movieRelease;
  Future<DateTime?> pick([DateTime? initial]) async {
    final now = DateTime.now();
    return showDatePicker(
      context: context,
      initialDate:
          initial == null || initial.isAfter(now) || initial.year < 1880
          ? now
          : initial,
      firstDate: DateTime(1880),
      lastDate: now,
    );
  }

  void selectStatus(String value) => setState(() {
    statusChanged = true;
    status = value;
    if (!movie && value == 'completed') {
      watched.addAll(
        episodes.values.where((e) => e.available).map((e) => e.key),
      );
    }
  });
  void mark(Iterable<Episode> eps, bool value) => setState(() {
    for (final ep in eps) {
      if (value) {
        if (ep.available) watched.add(ep.key);
      } else {
        watched.remove(ep.key);
      }
    }
    if (value && status == 'plantowatch' || !value && status == 'completed') {
      status = 'watching';
    }
  });
  Future<void> submit({bool delete = false}) async {
    if (busy) return;
    if (preparing || failed) {
      setState(() => error = 'Wait for the entry to finish syncing or retry.');
      return;
    }
    if (delete) {
      final ok = await showDialog<bool>(
        context: context,
        animationStyle: context.thadamAnimationStyle,
        builder: (ctx) => AlertDialog(
          title: const Text('Remove from Simkl?'),
          content: Text(
            'Remove ${widget.title.title} and its watch history from your Simkl library?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Remove'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    final now = DateTime.now();
    DateTime date(EpisodeKey? key) {
      final value = switch (mode) {
        _DateMode.now => now,
        _DateMode.release =>
          key == null
              ? movieRelease ?? widget.title.release
              : episodes[key]?.date,
        _DateMode.custom => custom,
      };
      if (value == null || value.isAfter(now)) {
        throw const FormatException('Choose an available watch date.');
      }
      return value;
    }

    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (widget.generation != simkl.generation) {
        throw StateError('Account changed');
      }
      if (!delete) {
        if (movie &&
            status == 'completed' &&
            (entry?.status != status || changeMovieDate)) {
          if (mode == _DateMode.release && widget.title.release == null) {
            movieRelease = (await simkl.details(widget.title)).release;
          }
          date(null);
        }
        for (final key in watched.difference(entry?.watched ?? {})) {
          date(key);
        }
      }
      await simkl.save(
        widget.title,
        entry,
        status: status,
        rating: rating,
        watched: watched,
        watchDate: date,
        delete: delete,
        changeMovieDate: changeMovieDate,
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = e is FormatException
              ? e.message
              : 'Could not confirm all changes. Refresh My List before trying again.';
        });
      }
    }
  }

  Widget season(int number) {
    final eps = groups[number]!;
    final done = eps.where((e) => watched.contains(e.key)).toList();
    final left = eps
        .where((e) => e.available && !watched.contains(e.key))
        .toList();
    final c = context.thadamColors;
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                widget.title.kind == Kind.tv ? 'Season $number' : 'Episodes',
                style: TextStyle(color: c.text, fontWeight: FontWeight.w600),
              ),
            ),
            IconButton(
              tooltip: 'Undo last watched episode',
              onPressed: done.isEmpty ? null : () => mark([done.last], false),
              icon: const Icon(LucideIcons.minus, size: 19),
            ),
            Column(
              children: [
                Text(
                  '${done.length} / ${eps.length}',
                  style: TextStyle(color: c.text, fontWeight: FontWeight.bold),
                ),
                TextButton(
                  onPressed: left.isEmpty ? null : () => mark(left, true),
                  child: const Text('Max'),
                ),
              ],
            ),
            IconButton(
              tooltip: 'Watch next episode',
              onPressed: left.isEmpty ? null : () => mark([left.first], true),
              icon: const Icon(LucideIcons.plus, size: 19),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.title;
    final c = context.thadamColors;
    final order = groups.keys.toList();
    final existingMovie = movie && entry?.status == 'completed';
    return EntryEditorSheet(
      title: t.title,
      coverUrl: t.media.coverImage,
      isAdult: t.media.isAdult,
      total: movie
          ? null
          : episodes.isEmpty
          ? t.media.episodes
          : episodes.length,
      media: movie ? 'Movie' : t.kind.label,
      isAnime: true,
      editing: entry != null,
      saving: busy,
      error: error,
      onSave: submit,
      onDelete: entry == null ? null : () => submit(delete: true),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
        children: [
          _heading(context, 'Status'),
          LayoutBuilder(
            builder: (context, size) {
              final split =
                  size.maxWidth >= 300 &&
                  MediaQuery.textScalerOf(context).scale(14) <= 18;
              return Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  for (final value in t.kind.statuses)
                    SizedBox(
                      width: split ? (size.maxWidth - 10) / 2 : size.maxWidth,
                      child: entryStatusButton(
                        c,
                        statusLabels[value]!,
                        switch (value) {
                          'completed' => LucideIcons.circle_check,
                          'hold' => LucideIcons.pause,
                          'dropped' => LucideIcons.x,
                          'plantowatch' => LucideIcons.clock,
                          _ => LucideIcons.play,
                        },
                        switch (value) {
                          'completed' => c.success,
                          'dropped' => c.error,
                          'hold' => c.warning,
                          'plantowatch' => c.info,
                          _ => c.accent,
                        },
                        status == value,
                        () => selectStatus(value),
                      ),
                    ),
                ],
              );
            },
          ),
          if (preparing && !movie)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                t.kind == Kind.tv ? 'Season progress' : 'Episode progress',
              ),
              trailing: Text(
                '${entry?.count ?? 0} / ${t.media.episodes ?? "–"}',
              ),
            ),
          if (failed)
            _retry(() {
              setState(() {
                preparing = true;
                failed = false;
                error = null;
              });
              prepare(retry: true);
            }),
          if (order.isNotEmpty) ...[
            _heading(
              context,
              t.kind == Kind.tv ? 'Season progress' : 'Episode progress',
            ),
            entryPanel(
              context,
              Column(
                children: [
                  for (final n in order) ...[
                    if (n != order.first) Divider(color: c.border),
                    season(n),
                  ],
                ],
              ),
            ),
          ],
          if (existingMovie && status == 'completed')
            CheckboxListTile(
              value: changeMovieDate,
              onChanged: (v) => setState(() => changeMovieDate = v == true),
              title: const Text('Change watch date'),
            ),
          if (order.isNotEmpty ||
              movie &&
                  status == 'completed' &&
                  (!existingMovie || changeMovieDate)) ...[
            _heading(
              context,
              movie ? 'Watch date' : 'Watch dates for new episodes',
            ),
            _Segments(
              const {
                _DateMode.now: (LucideIcons.clock, 'Now'),
                _DateMode.release: (LucideIcons.calendar, 'Release'),
                _DateMode.custom: (LucideIcons.pencil, 'Custom'),
              },
              mode,
              (v) => setState(() => mode = v),
            ),
            if (mode == _DateMode.custom)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  custom == null
                      ? 'Choose date'
                      : MaterialLocalizations.of(
                          context,
                        ).formatMediumDate(custom!),
                ),
                trailing: const Icon(LucideIcons.calendar),
                onTap: () async {
                  final picked = await pick(custom);
                  if (mounted && picked != null) {
                    setState(() => custom = picked);
                  }
                },
              ),
          ],
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _heading(context, 'Your rating'),
              TextButton(
                onPressed: () => setState(() {
                  ratingChanged = true;
                  rating = 0;
                }),
                child: Text(rating == 0 ? 'Unrated' : '$rating / 10 · Clear'),
              ),
            ],
          ),
          entryRatingPanel(
            context,
            Row(
              children: [
                for (int i = 1; i <= 10; i++)
                  Expanded(
                    child: IconButton(
                      tooltip: '$i out of 10',
                      padding: EdgeInsets.zero,
                      onPressed: () => setState(() {
                        ratingChanged = true;
                        rating = i;
                      }),
                      icon: Icon(
                        i <= rating
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        color: i <= rating ? c.star : c.textMuted,
                        size: 24,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
