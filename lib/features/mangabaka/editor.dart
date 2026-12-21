part of 'shell.dart';

class _Editor extends StatefulWidget {
  final Json series;
  final Json? entry;
  const _Editor(this.series, this.entry);
  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  final form = GlobalKey<FormState>();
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
      if (!form.currentState!.validate()) return;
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
      mangaBaka.revision.value++;
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() {
          saving = false;
          error = problem(e);
        });
      }
    }
  }

  Widget number(
    String key,
    String label, {
    int max = 10000,
    bool integer = false,
  }) => TextFormField(
    initialValue: widget.entry?[key]?.toString() ?? '',
    decoration: InputDecoration(labelText: label),
    keyboardType: TextInputType.numberWithOptions(decimal: !integer),
    validator: (v) {
      if (v == null || v.isEmpty) return null;
      final value = integer ? int.tryParse(v) : num.tryParse(v);
      return value != null && value.isFinite && value >= 0 && value <= max
          ? null
          : 'Use 0–$max';
    },
    onChanged: (v) => changes[key] = num.tryParse(v),
  );

  Widget date(String key, String label) {
    final value = (changes.containsKey(key) ? changes[key] : widget.entry?[key])
        ?.toString()
        .split('T')
        .first;
    return ListTile(
      contentPadding: EdgeInsets.zero,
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
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 12,
      ),
      child: SingleChildScrollView(
        child: AbsorbPointer(
          absorbing: saving,
          child: Form(
            key: form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                _heading(context, _title(widget.series)),
                Wrap(
                  runSpacing: 8,
                  spacing: 8,
                  children: [
                    for (final option in _states.entries)
                      ThadamOutlineChip(
                        label: option.value,
                        vibrant: true,
                        selected: state == option.key,
                        onTap: () => setState(() {
                          state = option.key;
                          changes['state'] = state;
                        }),
                      ),
                  ],
                ),
                Row(
                  children: [
                    Expanded(child: number('progress_chapter', 'Chapters')),
                    const SizedBox(width: 16),
                    Expanded(child: number('progress_volume', 'Volumes')),
                  ],
                ),
                Row(
                  children: [
                    Expanded(
                      child: number(
                        'rating',
                        'Rating / 100',
                        max: 100,
                        integer: true,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: number(
                        'number_of_rereads',
                        'Rereads',
                        max: 1000,
                        integer: true,
                      ),
                    ),
                  ],
                ),
                date('start_date', 'Started'),
                date('finish_date', 'Finished'),
                TextFormField(
                  initialValue: widget.entry?['note'],
                  minLines: 1,
                  maxLines: 5,
                  decoration: const InputDecoration(labelText: 'Notes'),
                  onChanged: (v) => changes['note'] = v.isEmpty ? null : v,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Private entry'),
                  value: private,
                  onChanged: (v) => setState(() {
                    private = v;
                    changes['is_private'] = v;
                  }),
                ),
                _heading(context, 'My Lists'),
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
                const SizedBox(height: 16),
                if (error != null)
                  Text(
                    error!,
                    style: TextStyle(color: context.thadamColors.error),
                  ),
                FilledButton(
                  onPressed: submit,
                  child: saving ? const ThadamSpinner() : const Text('Save'),
                ),
                if (widget.entry != null)
                  TextButton(
                    onPressed: () => submit(remove: true),
                    child: Text(
                      'Remove from library',
                      style: TextStyle(color: context.thadamColors.error),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
