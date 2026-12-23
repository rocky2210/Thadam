part of 'shell.dart';

enum _StackAction {
  vote(
    'votes',
    'has_voted',
    'vote_count',
    'Upvote',
    'Upvoted',
    'Remove upvote',
    LucideIcons.arrow_up,
  ),
  follow(
    'followed',
    'has_followed',
    'follow_count',
    'Follow',
    'Following',
    'Unfollow',
    LucideIcons.bell,
  ),
  save(
    'saved',
    'has_saved',
    'save_count',
    'Save',
    'Saved',
    'Unsave',
    LucideIcons.bookmark,
  );

  const _StackAction(
    this.path,
    this.flag,
    this.count,
    this.label,
    this.selectedLabel,
    this.undo,
    this.icon,
  );
  final String path, flag, count, label, selectedLabel, undo;
  final IconData icon;
}

class _StackActions extends StatefulWidget {
  const _StackActions(this.stack, {super.key});
  final Json stack;
  @override
  State<_StackActions> createState() => _StackActionsState();
}

class _StackActionsState extends State<_StackActions> {
  Json? status;
  bool busy = false;
  Object? error;
  int get id => widget.stack['id'];

  @override
  void initState() {
    super.initState();
    if (mangaBaka.connected) load();
  }

  Future<void> load() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await mangaBaka.request(
        '/v2/my/stacks/status',
        query: {'id': '$id'},
      );
      status = rows(result['data']).where((row) => row['id'] == id).firstOrNull;
      if (status == null) {
        throw const MangaBakaError('Could not load stack status.');
      }
    } catch (e) {
      error = e;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void accounts() => _open(context, const AccountsSettingsScreen());

  Future<void> toggle(_StackAction action) async {
    if (busy) return;
    if (!mangaBaka.connected) {
      accounts();
      return;
    }
    final previous = status;
    if (previous == null) return;
    final remove = previous[action.flag] == true;
    if (action == _StackAction.save &&
        remove &&
        previous['has_followed'] == true) {
      final confirmed = await showDialog<bool>(
        context: context,
        animationStyle: context.thadamAnimationStyle,
        builder: (ctx) => AlertDialog(
          title: const Text('Unsave and unfollow?'),
          content: const Text(
            'MangaBaka will also stop following this stack when you remove it from Saved.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Unsave and unfollow'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
    }
    setState(() => busy = true);
    try {
      final result = await mangaBaka.request(
        '/v2/my/stacks/${action.path}/$id',
        method: remove ? 'DELETE' : 'PUT',
      );
      final next = object(result['data']);
      final expected = !remove;
      if (next['id'] != id || next[action.flag] != expected) {
        throw const MangaBakaError('Could not update this stack.');
      }
      status = next;
      final revision = mangaBaka.stackRevisions.value;
      mangaBaka.stackRevisions.value = (
        saved:
            revision.saved +
            (previous['has_saved'] != next['has_saved'] ? 1 : 0),
        followed:
            revision.followed +
            (previous['has_followed'] != next['has_followed'] ? 1 : 0),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        ThadamSnackBar(
          content: Text(problem(e)),
          action: e is MangaBakaError && e.status == 403
              ? SnackBarAction(
                  label: 'Accounts',
                  onPressed: () {
                    if (mounted) accounts();
                  },
                )
              : null,
        ),
      );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (error != null) return _retry(error, load);
    if (status == null && busy) return const Center(child: ThadamSpinner());
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [for (final action in _StackAction.values) button(action)],
    );
  }

  Widget button(_StackAction action) {
    final active = status?[action.flag] == true;
    final count = status?[action.count] ?? widget.stack[action.count];
    final label = active ? action.selectedLabel : action.label;
    return Tooltip(
      message: active ? action.undo : action.label,
      child: ThadamOutlineChip(
        icon: action.icon,
        selected: active,
        vibrant: true,
        compact: true,
        label: count == null ? label : '$label · $count',
        onTap: busy ? null : () => toggle(action),
      ),
    );
  }
}
