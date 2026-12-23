part of 'shell.dart';

void _showChapterToast(BuildContext context, Json series, num chapter) {
  final number = chapter == chapter.toInt() ? chapter.toInt() : chapter;
  ScaffoldMessenger.of(context).showSnackBar(
    ThadamSnackBar(
      content: Text('${_title(series)} · Chapter $number updated'),
      duration: const Duration(seconds: 2),
    ),
  );
}

Future<void> _edit(BuildContext context, Json series, Json? entry) async {
  final chapter = await showModalBottomSheet<num>(
    context: context,
    sheetAnimationStyle: context.thadamAnimationStyle,
    isScrollControlled: true,
    enableDrag: false,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * .94,
    ),
    builder: (_) => _Editor(series, entry),
  );
  if (context.mounted &&
      chapter != null &&
      chapter != (entry?['progress_chapter'] ?? 0)) {
    _showChapterToast(context, series, chapter);
  }
}

class _Editor extends StatefulWidget {
  final Json series;
  final Json? entry;
  const _Editor(this.series, this.entry);
  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  final changes = <String, dynamic>{};
  late final selected = rows(
    widget.entry?['Entries'],
  ).map((e) => e['library_list_id'] as int).toSet();
  late String state = widget.entry?['state'] ?? 'reading';
  late bool private = widget.entry?['is_private'] ?? false;
  bool saving = false;
  String? error;
  String get path => "/v1/my/library/${widget.series['id']}";

  Future<void> submit({bool remove = false}) async {
    if (saving) return;
    if (remove) {
      final confirmed = await showDialog<bool>(
        context: context,
        animationStyle: context.thadamAnimationStyle,
        builder: (ctx) => AlertDialog(
          title: const Text('Remove from library?'),
          content: const Text(
            'This removes progress, notes and list membership for this title on MangaBaka.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Remove'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
    } else {
      if (widget.entry == null) changes['state'] = state;
      if (changes.isEmpty) {
        Navigator.pop(context);
        return;
      }
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await mangaBaka.request(
        path,
        method: remove
            ? 'DELETE'
            : widget.entry == null
            ? 'POST'
            : 'PATCH',
        body: remove ? null : changes,
      );
      mangaBaka.entryChanged(widget.series['id'], remove ? null : changes);
      if (mounted) {
        if (!remove &&
            changes['state'] == 'completed' &&
            widget.entry?['state'] != 'completed') {
          showThadamConfetti(context);
        }
        Navigator.pop<num>(
          context,
          remove ? null : changes['progress_chapter'] as num?,
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          saving = false;
          error = problem(e);
        });
      }
    }
  }

  num value(String key) => changes[key] ?? widget.entry?[key] ?? 0;

  String? beforeCompletion;
  @override
  void initState() {
    super.initState();
    final total = widget.series['total_chapters'] as num?;
    if (total != null &&
        total > 0 &&
        value('progress_chapter') >= total &&
        (state == 'reading' || state == 'rereading')) {
      beforeCompletion = state;
      state = 'completed';
      changes['state'] = state;
    }
  }

  void setProgress(String key, num progress) {
    setState(() {
      changes[key] = progress;
      if (key != 'progress_chapter') return;
      final total = widget.series['total_chapters'] as num?;
      if (total == null || total <= 0) return;
      if (progress >= total && state != 'completed') {
        beforeCompletion = state;
        state = 'completed';
        changes['state'] = state;
      } else if (progress < total && beforeCompletion != null) {
        state = beforeCompletion!;
        changes['state'] = state;
        beforeCompletion = null;
      }
    });
  }

  Future<void> enterProgress(String key, String title) async {
    final form = GlobalKey<FormState>();
    var text = value(key).toString();
    final result = await showDialog<num>(
      context: context,
      animationStyle: context.thadamAnimationStyle,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Form(
          key: form,
          child: TextFormField(
            initialValue: text,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (v) => text = v.trim(),
            validator: (v) {
              final n = num.tryParse(text);
              return n != null && n >= 0 && n <= 10000
                  ? null
                  : 'Enter a number from 0 to 10000';
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                Navigator.pop(ctx, num.parse(text));
              }
            },
            child: const Text('Done'),
          ),
        ],
      ),
    );
    if (mounted && result != null) setProgress(key, result);
  }

  Widget progress(String key, String title, num? total) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _heading(context, title),
      entryProgress(
        context,
        value(key),
        total,
        (v) => setProgress(key, v),
        context.thadamColors.forStatus(_cardStates[state]!),
        maximum: 10000,
        onEdit: () => enterProgress(key, title),
        onMax: total == null || total <= 0 || total > 10000
            ? null
            : () => setProgress(key, total),
      ),
    ],
  );

  Widget date(String key, String label) {
    final value = (changes.containsKey(key) ? changes[key] : widget.entry?[key])
        ?.toString()
        .split('T')
        .first;
    return ListTile(
      shape: entryDateShape(context),
      contentPadding: context.thadamColors.minimal
          ? const EdgeInsets.symmetric(horizontal: 12)
          : EdgeInsets.zero,
      title: Text(label),
      subtitle: Text(value ?? 'Not set'),
      trailing: value == null
          ? const Icon(LucideIcons.calendar)
          : IconButton(
              tooltip: 'Clear date',
              onPressed: () => setState(() => changes[key] = null),
              icon: const Icon(LucideIcons.x),
            ),
      onTap: () async {
        final chosen = await showDatePicker(
          context: context,
          initialDate: DateTime.tryParse(value ?? '') ?? DateTime.now(),
          firstDate: DateTime(1679),
          lastDate: DateTime(2262, 12, 31),
        );
        if (chosen != null && mounted) {
          setState(
            () => changes[key] = chosen.toIso8601String().split('T').first,
          );
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    final score = value('rating');
    final repeats = value('number_of_rereads');
    return EntryEditorSheet(
      title: _title(widget.series),
      coverUrl: _cover(widget.series),
      isAdult: _adult(widget.series),
      media: _formats[widget.series['type']] ?? 'Manga',
      total: widget.series['total_chapters'],
      editing: widget.entry != null,
      saving: saving,
      error: error,
      onSave: submit,
      onDelete: widget.entry == null ? null : () => submit(remove: true),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
        children: [
          _heading(context, 'Status'),
          LayoutBuilder(
            builder: (context, constraints) {
              final two =
                  constraints.maxWidth >= 300 &&
                  MediaQuery.textScalerOf(context).scale(14) <= 18;
              return Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  for (final option in _states.entries)
                    SizedBox(
                      width: two
                          ? (constraints.maxWidth - 10) / 2
                          : constraints.maxWidth,
                      child: entryStatusButton(
                        colors,
                        option.value,
                        _stateIcons[option.key]!,
                        option.key == 'considering'
                            ? colors.accent
                            : colors.forStatus(_cardStates[option.key]!),
                        state == option.key,
                        () => setState(() {
                          beforeCompletion = null;
                          state = option.key;
                          changes['state'] = state;
                        }),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          progress(
            'progress_chapter',
            'Chapters read',
            widget.series['total_chapters'],
          ),
          progress(
            'progress_volume',
            'Volumes read',
            widget.series['final_volume'],
          ),
          _heading(context, 'Your rating'),
          entryRatingPanel(
            context,
            Column(
              children: [
                Text(score == 0 ? 'Unrated' : '$score / 100'),
                Slider(
                  value: score.toDouble().clamp(0, 100),
                  max: 100,
                  divisions: 100,
                  onChanged: (v) =>
                      setState(() => changes['rating'] = v.round()),
                ),
              ],
            ),
          ),
          if (colors.minimal) Divider(color: colors.border, height: 24),
          ExpansionTile(
            expansionAnimationStyle: context.thadamAnimationStyle,
            title: _heading(context, 'My Lists'),
            tilePadding: EdgeInsets.zero,
            children: [
              _Load(
                mangaBaka.lists,
                (lists, _) => Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (lists.isEmpty)
                      const Text('Create lists in My Library → My Lists.'),
                    for (final list in lists)
                      ThadamOutlineChip(
                        label: list['name'],
                        vibrant: true,
                        selected: selected.contains(list['id']),
                        onTap: () => setState(() {
                          if (!selected.remove(list['id'])) {
                            selected.add(list['id']);
                          }
                          changes['lists'] = selected.toList();
                        }),
                      ),
                  ],
                ),
              ),
            ],
          ),
          ExpansionTile(
            expansionAnimationStyle: context.thadamAnimationStyle,
            title: _heading(context, 'Details & history'),
            tilePadding: EdgeInsets.zero,
            children: [
              entryPanel(
                context,
                Column(
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Rereads'),
                      subtitle: Text('$repeats'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final delta in [-1, 1])
                            IconButton(
                              tooltip: delta < 0
                                  ? 'Decrease rereads'
                                  : 'Increase rereads',
                              icon: Icon(
                                delta < 0
                                    ? LucideIcons.minus
                                    : LucideIcons.plus,
                              ),
                              onPressed:
                                  repeats + delta < 0 || repeats + delta > 1000
                                  ? null
                                  : () => setState(
                                      () => changes['number_of_rereads'] =
                                          repeats + delta,
                                    ),
                            ),
                        ],
                      ),
                    ),
                    Divider(color: colors.border),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Private entry'),
                      value: private,
                      onChanged: (v) => setState(() {
                        private = v;
                        changes['is_private'] = v;
                      }),
                    ),
                    Divider(color: colors.border),
                    date('start_date', 'Started'),
                    date('finish_date', 'Finished'),
                  ],
                ),
              ),
            ],
          ),
          _heading(context, 'Personal notes'),
          TextFormField(
            initialValue: changes.containsKey('note')
                ? changes['note']
                : widget.entry?['note'],
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(
              hintText: 'Write your thoughts about this series',
            ),
            onChanged: (v) => changes['note'] = v.isEmpty ? null : v,
          ),
        ],
      ),
    );
  }
}
