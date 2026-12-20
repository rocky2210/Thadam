import 'dart:async';

import 'package:thadam/core/di/service_locator.dart';
import 'package:thadam/core/network/anilist_client.dart';
import 'package:thadam/core/settings/settings_enums.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/theme/app_typography.dart';
import 'package:thadam/core/widgets/thadam_snack_bar.dart';
import 'package:thadam/core/widgets/design/thadam_spinner.dart';
import 'package:thadam/features/list/services/media_list_store.dart';
import 'package:thadam/features/list/models/custom_list_options.dart';
import 'package:thadam/core/widgets/design/thadam_media_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

String listEntryStatusLabel(String status, bool isAnime) => switch (status) {
  'CURRENT' => isAnime ? 'Watching' : 'Reading',
  'PLANNING' => isAnime ? 'Plan to watch' : 'Plan to read',
  'COMPLETED' => 'Completed',
  'PAUSED' => 'On hold',
  'DROPPED' => 'Dropped',
  'REPEATING' => isAnime ? 'Rewatching' : 'Rereading',
  _ => status,
};

class ListEntryEditor extends StatefulWidget {
  const ListEntryEditor({
    super.key,
    required this.mediaId,
    required this.title,
    required this.coverUrl,
    required this.isAnime,
    required this.onSaved,
    this.existingEntry,
    this.isAdult,
    this.releaseDate,
    this.episodeDuration,
    this.maxEpisodes,
    this.maxChapters,
    this.maxVolumes,
  });

  final int mediaId;
  final String title;
  final String coverUrl;
  final bool isAnime;
  final bool? isAdult;
  final ValueChanged<Map<String, dynamic>?> onSaved;
  final Map<String, dynamic>? existingEntry;
  final Map<String, dynamic>? releaseDate;
  final int? episodeDuration;
  final int? maxEpisodes;
  final int? maxChapters;
  final int? maxVolumes;

  @override
  State<ListEntryEditor> createState() => _ListEntryEditorState();
}

class _ListEntryEditorState extends State<ListEntryEditor> {
  static const _statuses = {
    'CURRENT': LucideIcons.play,
    'PLANNING': LucideIcons.clock,
    'COMPLETED': LucideIcons.circle_check,
    'PAUSED': LucideIcons.pause,
    'DROPPED': LucideIcons.x,
    'REPEATING': LucideIcons.repeat,
  };

  final _client = getIt<AnilistClient>();
  late final TextEditingController _notes;
  late String _status;
  late int _progress;
  late int _volumes;
  late int _repeat;
  late double _score;
  late bool _private;
  Map<String, dynamic>? _started;
  Map<String, dynamic>? _finished;
  bool _startedChanged = false;
  bool _finishedChanged = false;
  bool _saving = false;
  bool _loadingCustomLists = false;
  bool _customListsFailed = false;
  List<String>? _customListNames;
  Set<String> _originalCustomLists = {};
  Set<String> _selectedCustomLists = {};

  Future<({List<String> names, Set<String> selected})> _fetchCustomLists(
    int viewerId,
  ) async {
    final data = await _client.query(
      r'''query EntryCustomLists($id: Int!, $type: MediaType!) {
        Viewer { id mediaListOptions { animeList { customLists } mangaList { customLists } } }
        Media(id: $id, type: $type) { mediaListEntry { customLists } }
      }''',
      variables: {
        'id': widget.mediaId,
        'type': widget.isAnime ? 'ANIME' : 'MANGA',
      },
    );
    if (_client.viewerId != viewerId || data['Viewer']?['id'] != viewerId) {
      throw StateError('The active AniList account changed.');
    }
    final options = data['Viewer']?['mediaListOptions'];
    return (
      names: customListNames(
        options?[widget.isAnime ? 'animeList' : 'mangaList'],
      ),
      selected: enabledCustomLists(
        data['Media']?['mediaListEntry']?['customLists'],
      ),
    );
  }

  Future<void> _loadCustomLists() async {
    final viewerId = _client.viewerId;
    if (viewerId == null || _loadingCustomLists || _customListNames != null) {
      return;
    }
    setState(() {
      _loadingCustomLists = true;
      _customListsFailed = false;
    });
    try {
      final result = await _fetchCustomLists(viewerId);
      if (!mounted) return;
      setState(() {
        _customListNames = result.names;
        _originalCustomLists = result.selected;
        _selectedCustomLists = {...result.selected};
      });
    } catch (_) {
      if (mounted) setState(() => _customListsFailed = true);
    } finally {
      if (mounted) setState(() => _loadingCustomLists = false);
    }
  }

  Future<List<String>?> _updatedCustomLists() async {
    final added = _selectedCustomLists.difference(_originalCustomLists);
    final removed = _originalCustomLists.difference(_selectedCustomLists);
    if (added.isEmpty && removed.isEmpty) return null;
    final viewerId = _client.viewerId;
    if (viewerId == null) throw StateError('Reconnect your AniList account.');
    final latest = await _fetchCustomLists(viewerId);
    if (!latest.names.toSet().containsAll(added)) {
      throw StateError(
        'A custom list changed on AniList. Reopen this editor and try again.',
      );
    }
    return latest.selected.difference(removed).union(added).toList();
  }

  int? get _total => widget.isAnime ? widget.maxEpisodes : widget.maxChapters;

  @override
  void initState() {
    super.initState();
    final entry = widget.existingEntry;
    _status = entry?['status'] as String? ?? 'CURRENT';
    _progress = entry?['progress'] as int? ?? 0;
    _volumes = entry?['progressVolumes'] as int? ?? 0;
    _repeat = entry?['repeat'] as int? ?? 0;
    _score = (entry?['score'] as num?)?.toDouble() ?? 0;
    _private = entry?['private'] == true;
    _notes = TextEditingController(text: entry?['notes'] as String?);
    _started = entry?['startedAt'] as Map<String, dynamic>?;
    _finished = entry?['completedAt'] as Map<String, dynamic>?;
  }

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() => _submit(() async {
    final viewerId = _client.viewerId;
    final customLists = await _updatedCustomLists();
    if (viewerId == null || _client.viewerId != viewerId) {
      throw StateError('The active AniList account changed.');
    }
    const mutation = r'''
      mutation UpdateEntry($mediaId: Int, $status: MediaListStatus,
        $score: Float, $progress: Int, $volumes: Int, $repeat: Int,
        $private: Boolean, $notes: String, $started: FuzzyDateInput,
        $finished: FuzzyDateInput, $customLists: [String], $includeCustomLists: Boolean!) {
        SaveMediaListEntry(mediaId: $mediaId, status: $status, score: $score,
          progress: $progress, progressVolumes: $volumes, repeat: $repeat,
          private: $private, notes: $notes, startedAt: $started,
          completedAt: $finished, customLists: $customLists) {
          id status score progress progressVolumes repeat private notes updatedAt
          customLists @include(if: $includeCustomLists)
          startedAt { year month day }
          completedAt { year month day }
        }
      }
    ''';
    final result = await _client.query(
      mutation,
      variables: {
        'mediaId': widget.mediaId,
        'status': _status,
        'score': _score,
        'progress': _progress,
        'includeCustomLists': customLists != null,
        'customLists': ?customLists,
        if (!widget.isAnime) 'volumes': _volumes,
        if (_repeat != (widget.existingEntry?['repeat'] ?? 0))
          'repeat': _repeat,
        if (_private != (widget.existingEntry?['private'] ?? false))
          'private': _private,
        if (_notes.text != (widget.existingEntry?['notes'] ?? ''))
          'notes': _notes.text,
        if (_startedChanged)
          'started':
              _started ??
              <String, int?>{'year': null, 'month': null, 'day': null},
        if (_finishedChanged)
          'finished':
              _finished ??
              <String, int?>{'year': null, 'month': null, 'day': null},
      },
    );
    return result['SaveMediaListEntry'] as Map<String, dynamic>? ??
        (throw StateError('AniList did not return the saved entry.'));
  });

  Future<void> _delete() async {
    final id = widget.existingEntry?['id'] as int?;
    if (id == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove list entry?'),
        content: Text(
          'Remove ${widget.title} and its progress from your AniList.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    await _submit(() async {
      final result = await _client.query(
        r'mutation RemoveEntry($id: Int) { DeleteMediaListEntry(id: $id) { deleted } }',
        variables: {'id': id},
      );
      if (result['DeleteMediaListEntry']?['deleted'] != true) {
        throw StateError('AniList did not remove the entry.');
      }
      return null;
    });
  }

  Future<void> _submit(Future<Map<String, dynamic>?> Function() action) async {
    if (_saving) return;
    final viewerId = _client.viewerId;
    final mediaType = widget.isAnime ? 'ANIME' : 'MANGA';
    final existingId = widget.existingEntry?['id'] as int?;
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    try {
      final entry = await action();
      final entryId = entry?['id'] as int? ?? existingId;
      if (viewerId != null && entryId != null) {
        unawaited(
          getIt<MediaListStore>().applySavedEntry(
            viewerId,
            mediaType,
            entryId,
            entry,
          ),
        );
      }
      widget.onSaved(entry);
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        ThadamSnackBar(content: Text('Could not update your list. $error')),
      );
    }
  }

  void _setDate(bool start, Map<String, dynamic>? date) {
    setState(() {
      if (start) {
        _started = date;
        _startedChanged = true;
      } else {
        _finished = date;
        _finishedChanged = true;
      }
    });
  }

  String? _dateLabel(Map<String, dynamic>? date) {
    if (date?['year'] case final int year) {
      final month = date?['month'];
      final day = date?['day'];
      return [
        '$year',
        if (month != null) '$month'.padLeft(2, '0'),
        if (month != null && day != null) '$day'.padLeft(2, '0'),
      ].join('-');
    }
    return null;
  }

  Future<void> _pickDate(bool start) async {
    final date = start ? _started : _finished;
    final now = DateTime.now();
    final year = date?['year'] as int? ?? now.year;
    final selected = await showDatePicker(
      context: context,
      initialDate: _dateLabel(date) == null
          ? now
          : DateTime(
              year,
              date?['month'] as int? ?? 1,
              date?['day'] as int? ?? 1,
            ),
      firstDate: DateTime(year < 1900 ? year : 1900),
      lastDate: DateTime(year > now.year + 5 ? year : now.year + 5, 12, 31),
    );
    if (selected == null || !mounted) return;
    _setDate(start, {
      'year': selected.year,
      'month': selected.month,
      'day': selected.day,
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    final total = _total;
    final duration = widget.episodeDuration ?? 0;
    final minutes = _progress * duration;
    final media = widget.isAnime ? 'Anime' : 'Manga';
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return PopScope(
      canPop: !_saving,
      child: Padding(
        padding: EdgeInsets.only(bottom: keyboard),
        child: Material(
          color: colors.background,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          clipBehavior: Clip.antiAlias,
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
                padding: const EdgeInsets.fromLTRB(18, 8, 8, 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.existingEntry == null
                            ? 'Add to list'
                            : 'Update entry',
                        style: AppTypography.display(
                          color: colors.text,
                          fontSize: 22,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close entry editor',
                      onPressed: _saving ? null : () => Navigator.pop(context),
                      icon: const Icon(LucideIcons.x),
                    ),
                  ],
                ),
              ),
              if (keyboard == 0)
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: SizedBox(
                          width: 40,
                          height: 56,
                          child: widget.coverUrl.isEmpty
                              ? ColoredBox(color: colors.surface)
                              : ThadamMediaImage(
                                  isAdult: widget.isAdult,
                                  imageUrl: widget.coverUrl,
                                  fit: BoxFit.cover,
                                ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.sans(
                                color: colors.text,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              total == null
                                  ? media
                                  : '$media / $total ${widget.isAnime ? 'episodes' : 'chapters'}',
                              style: AppTypography.sans(
                                color: colors.textMuted,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              Divider(height: 1, color: colors.border),
              Expanded(
                child: IgnorePointer(
                  ignoring: _saving,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
                    children: [
                      _heading('Status'),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final columns =
                              constraints.maxWidth >= 300 &&
                                  MediaQuery.textScalerOf(context).scale(14) <=
                                      18
                              ? 2
                              : 1;
                          return Wrap(
                            spacing: 10,
                            runSpacing: 8,
                            children: [
                              for (final status in _statuses.entries)
                                SizedBox(
                                  width:
                                      (constraints.maxWidth -
                                          10 * (columns - 1)) /
                                      columns,
                                  child: _statusButton(
                                    status.key,
                                    status.value,
                                    colors,
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 22),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 10,
                          runSpacing: 4,
                          children: [
                            Text(
                              widget.isAnime
                                  ? 'Episodes watched'
                                  : 'Chapters read',
                              style: AppTypography.display(
                                color: colors.text,
                                fontSize: 16,
                              ),
                            ),
                            if (duration > 0 && widget.isAnime)
                              Text(
                                '${minutes ~/ 60}h ${minutes % 60}m watched',
                                style: AppTypography.sans(
                                  color: colors.textMuted,
                                  fontSize: 12,
                                ),
                              ),
                          ],
                        ),
                      ),
                      _progressCard(
                        _progress,
                        total,
                        (value) => setState(() => _progress = value),
                        onMax: () => setState(() {
                          _progress = total!;
                          _status = 'COMPLETED';
                        }),
                      ),
                      if (!widget.isAnime) ...[
                        const SizedBox(height: 22),
                        _heading('Volumes read'),
                        _progressCard(
                          _volumes,
                          widget.maxVolumes,
                          (value) => setState(() => _volumes = value),
                        ),
                      ],
                      const SizedBox(height: 22),
                      _heading('Your rating'),
                      _rating(colors),
                      _customListSection(colors),
                      const SizedBox(height: 12),
                      ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        title: Text(
                          'Details & history',
                          style: AppTypography.display(
                            color: colors.text,
                            fontSize: 17,
                          ),
                        ),
                        children: [_history(colors)],
                      ),
                      const SizedBox(height: 16),
                      _heading('Personal notes'),
                      TextField(
                        controller: _notes,
                        minLines: 3,
                        maxLines: 6,
                        maxLength: 6000,
                        decoration: const InputDecoration(
                          hintText: 'Write your thoughts about this series',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Divider(height: 1, color: colors.border),
              SafeArea(
                top: false,
                minimum: const EdgeInsets.fromLTRB(18, 10, 18, 10),
                child: Row(
                  children: [
                    if (widget.existingEntry?['id'] != null) ...[
                      IconButton.outlined(
                        tooltip: 'Remove list entry',
                        color: colors.error,
                        onPressed: _saving ? null : _delete,
                        icon: const Icon(LucideIcons.trash, size: 20),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 46),
                        ),
                        onPressed: _saving ? null : _save,
                        icon: _saving
                            ? const ThadamSpinner(size: 16, strokeWidth: 2)
                            : const Icon(LucideIcons.check, size: 18),
                        label: Text(
                          widget.existingEntry == null
                              ? 'Save to list'
                              : 'Save changes',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _heading(String label) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(
      label,
      style: AppTypography.display(
        color: context.thadamColors.text,
        fontSize: 17,
      ),
    ),
  );

  Widget _statusButton(String status, IconData icon, ThadamColors colors) {
    final selected = _status == status;
    return Semantics(
      selected: selected,
      child: OutlinedButton(
        onPressed: () => setState(() => _status = status),
        style: OutlinedButton.styleFrom(
          foregroundColor: selected ? colors.forStatus(status) : colors.text,
          textStyle: AppTypography.sans(
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
          backgroundColor: selected
              ? colors.forStatus(status).withValues(alpha: .17)
              : Colors.transparent,
          side: BorderSide(
            color: selected ? colors.forStatus(status) : colors.border,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          minimumSize: const Size(0, 46),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? colors.forStatus(status) : colors.textMuted,
            ),
            const SizedBox(width: 8),
            Flexible(child: Text(listEntryStatusLabel(status, widget.isAnime))),
          ],
        ),
      ),
    );
  }

  Widget _card(Widget child) {
    final colors = context.thadamColors;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.border),
        borderRadius: BorderRadius.circular(14),
      ),
      child: child,
    );
  }

  Widget _progressCard(
    int value,
    int? total,
    ValueChanged<int> onChange, {
    VoidCallback? onMax,
  }) {
    final colors = context.thadamColors;
    final knownTotal = total != null && total > 0;
    final limit = knownTotal && total >= value
        ? total
        : (knownTotal ? value : 1 << 31);
    void adjust(int step) => onChange((value + step).clamp(0, limit).toInt());
    ButtonStyle buttonStyle(OutlinedBorder shape, Size size) =>
        OutlinedButton.styleFrom(
          shape: shape,
          minimumSize: size,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          textStyle: AppTypography.sans(
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
          foregroundColor: colors.text,
          disabledForegroundColor: colors.textMuted.withValues(alpha: .55),
        ).copyWith(
          side: WidgetStateProperty.resolveWith(
            (states) => BorderSide(
              color: states.contains(WidgetState.disabled)
                  ? colors.border.withValues(alpha: .48)
                  : colors.border,
            ),
          ),
        );
    final rounded = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(8),
    );
    final stepStyle = buttonStyle(rounded, const Size(0, 42));
    final unitStyle = buttonStyle(const CircleBorder(), const Size.square(46));

    Widget stepButton(int step) => Expanded(
      child: OutlinedButton(
        style: stepStyle,
        onPressed: (step < 0 ? value > 0 : value < limit)
            ? () => adjust(step)
            : null,
        child: Text(step > 0 ? '+$step' : '$step'),
      ),
    );

    Widget unitButton(int step, String label, IconData icon) => Tooltip(
      message: label,
      child: OutlinedButton(
        style: unitStyle,
        onPressed: (step < 0 ? value > 0 : value < limit)
            ? () => adjust(step)
            : null,
        child: Icon(icon, size: 20),
      ),
    );

    return _card(
      Column(
        children: [
          Row(
            children: [
              stepButton(-10),
              const SizedBox(width: 6),
              stepButton(-5),
              const Spacer(),
              stepButton(5),
              const SizedBox(width: 6),
              stepButton(10),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              unitButton(-1, 'Decrease progress', LucideIcons.minus),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      knownTotal ? '$value / $total' : '$value',
                      textAlign: TextAlign.center,
                      style: AppTypography.display(
                        color: colors.text,
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (knownTotal)
                      OutlinedButton(
                        style: buttonStyle(rounded, const Size(48, 32)),
                        onPressed: onMax ?? () => onChange(total),
                        child: const Text('Max'),
                      ),
                  ],
                ),
              ),
              unitButton(1, 'Increase progress', LucideIcons.plus),
            ],
          ),
          if (knownTotal) ...[
            const SizedBox(height: 12),
            LinearProgressIndicator(
              minHeight: 4,
              borderRadius: BorderRadius.circular(6),
              value: (value / total).clamp(0.0, 1.0),
              color: colors.forStatus(_status),
            ),
          ],
        ],
      ),
    );
  }

  Widget _rating(ThadamColors colors) {
    final (max, divisions) = switch (SettingsManager().scoreFormat) {
      ScoreFormat.point100 => (100.0, 100),
      ScoreFormat.point10Decimal => (10.0, 100),
      ScoreFormat.point10 => (10.0, 10),
      ScoreFormat.point5 => (5.0, 5),
      ScoreFormat.point3 || ScoreFormat.smiley => (3.0, 3),
      ScoreFormat.heart => (1.0, 1),
    };
    return _card(
      Column(
        children: [
          Text(
            _score <= 0
                ? 'Unrated'
                : '${_score.toStringAsFixed(max == 10 && divisions == 100 ? 1 : 0)} / ${max.toInt()}',
            style: TextStyle(color: colors.text),
          ),
          if (max == 5)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var score = 1; score <= 5; score++)
                  Flexible(
                    child: IconButton(
                      tooltip: '$score out of 5',
                      onPressed: () => setState(
                        () => _score = _score == score ? 0 : score.toDouble(),
                      ),
                      icon: Icon(
                        _score >= score ? Icons.star : Icons.star_border,
                        color: _score >= score ? colors.star : colors.textMuted,
                      ),
                    ),
                  ),
              ],
            )
          else
            Slider(
              value: _score.clamp(0.0, max),
              max: max,
              divisions: divisions,
              onChanged: (value) => setState(() => _score = value),
            ),
        ],
      ),
    );
  }

  Widget _customListSection(ThadamColors colors) => ExpansionTile(
    tilePadding: EdgeInsets.zero,
    expandedCrossAxisAlignment: CrossAxisAlignment.start,
    title: Text(
      'Custom Lists',
      style: AppTypography.display(color: colors.text, fontSize: 16),
    ),
    onExpansionChanged: (expanded) {
      if (expanded) _loadCustomLists();
    },
    children: [
      if (_loadingCustomLists)
        const Padding(
          padding: EdgeInsets.all(12),
          child: Center(child: ThadamSpinner()),
        )
      else if (_customListsFailed)
        TextButton(
          onPressed: _loadCustomLists,
          child: const Text('Retry loading custom lists'),
        )
      else if (_customListNames?.isEmpty == true)
        Text(
          'You have no custom ${widget.isAnime ? 'anime' : 'manga'} lists on AniList.',
          style: AppTypography.sans(color: colors.textMuted, fontSize: 13),
        ),
      for (final name in _customListNames ?? const <String>[])
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(name),
          value: _selectedCustomLists.contains(name),
          onChanged: (selected) => setState(() {
            if (selected == true) {
              _selectedCustomLists.add(name);
            } else {
              _selectedCustomLists.remove(name);
            }
          }),
        ),
    ],
  );

  Widget _history(ThadamColors colors) => _card(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(widget.isAnime ? 'Rewatches' : 'Rereads'),
          subtitle: Text('$_repeat'),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Decrease repeat count',
                onPressed: _repeat > 0 ? () => setState(() => _repeat--) : null,
                icon: const Icon(LucideIcons.minus),
              ),
              IconButton(
                tooltip: 'Increase repeat count',
                onPressed: _repeat < 1000
                    ? () => setState(() => _repeat++)
                    : null,
                icon: const Icon(LucideIcons.plus),
              ),
            ],
          ),
        ),
        Divider(color: colors.border),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Private entry'),
          subtitle: const Text('Hidden from your public profile'),
          value: _private,
          onChanged: (value) => setState(() => _private = value),
        ),
        Divider(color: colors.border),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            const Text('Dates'),
            if (_dateLabel(widget.releaseDate) != null)
              TextButton(
                onPressed: () => _setDate(true, widget.releaseDate),
                child: const Text('Use release date'),
              ),
          ],
        ),
        _dateTile('Started', _started, true),
        _dateTile('Finished', _finished, false),
      ],
    ),
  );

  Widget _dateTile(String label, Map<String, dynamic>? date, bool start) {
    final formatted = _dateLabel(date);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label),
      subtitle: Text(formatted ?? 'Add date'),
      onTap: () => _pickDate(start),
      trailing: formatted == null
          ? const Icon(LucideIcons.calendar)
          : IconButton(
              tooltip: 'Clear $label date',
              onPressed: () => _setDate(start, null),
              icon: const Icon(LucideIcons.x),
            ),
    );
  }
}
