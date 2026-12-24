import 'package:thadam/features/home/widgets/home_layout.dart'
    show AccountPageTitle;
import 'package:thadam/core/network/anilist_client.dart';
import 'package:thadam/features/detail/widgets/list_entry_editor.dart';
import 'package:thadam/core/widgets/design/thadam_icon_toggle.dart';
import 'package:thadam/core/widgets/design/thadam_search_field.dart';
import 'package:thadam/core/widgets/thadam_snack_bar.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:shimmer/shimmer.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/theme/app_typography.dart';
import 'package:thadam/core/motion/app_motion.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/core/settings/sound_player.dart';
import 'package:thadam/core/settings/settings_enums.dart';
import 'package:thadam/core/widgets/design/thadam_nav.dart';
import 'package:thadam/core/di/service_locator.dart';
import 'package:thadam/core/widgets/design/thadam_refresh_indicator.dart';
import 'package:thadam/core/widgets/design/thadam_confetti.dart';
import 'package:thadam/features/auth/services/auth_service.dart';
import 'package:thadam/features/list/services/anime_list_service.dart';
import 'package:thadam/features/list/services/manga_list_service.dart';
import 'package:thadam/features/list/services/media_list_store.dart';
import 'package:thadam/features/list/models/media_list_models.dart';
import 'package:thadam/features/list/models/custom_list_options.dart';
import 'package:thadam/features/list/screens/custom_lists_screen.dart';
import 'package:thadam/features/list/widgets/list_back_to_top_button.dart';
import 'package:thadam/features/list/widgets/media_list_card.dart';
import 'package:thadam/features/list/widgets/thadam_list_tab_bar.dart';
import 'package:thadam/features/detail/screens/media_detail_screen.dart';
import 'package:thadam/features/home/models/home_models.dart';
import 'package:thadam/features/detail/services/anime_notification_service.dart';
import 'package:thadam/features/settings/screens/accounts_settings_screen.dart';

enum MediaListTabType { anime, manga }

enum _ListSort {
  lastUpdated,
  recentlyCompleted,
  releaseDate,
  nextRelease,
  title,
  score,
  progress,
}

class MediaListScreen extends StatefulWidget {
  final MediaListTabType initialType;
  final bool isActive;

  const MediaListScreen({
    super.key,
    this.initialType = MediaListTabType.anime,
    this.isActive = true,
  });

  @override
  State<MediaListScreen> createState() => _MediaListScreenState();
}

class _MediaListScreenState extends State<MediaListScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late TabController _tabController;
  final AnimeListService _animeService = getIt<AnimeListService>();
  final MangaListService _mangaService = getIt<MangaListService>();
  final MediaListStore _listStore = getIt<MediaListStore>();

  late MediaListTabType _activeType;
  MediaListCollection? _animeCollection;
  MediaListCollection? _mangaCollection;

  final _listRequests = <MediaListTabType, Future<void>>{};
  final _listRevisions = <MediaListTabType, int>{};
  final _lastRefreshed = <MediaListTabType, DateTime>{};
  Future<void>? _startupRestore;
  static const _refreshLabelThreshold = Duration(hours: 12);
  String? _error;
  bool? _gridView, _minimalGridView;
  bool _searchOpen = false;
  final FocusNode _searchFocus = FocusNode();
  String _searchQuery = '';
  final TextEditingController _searchCtrl = TextEditingController();
  final Map<String, ScrollController> _tabScrollControllers = {};
  final Map<int, Timer> _progressTimers = {};
  final _airingClock = ValueNotifier<int>(0);
  Timer? _airingTimer;
  final Map<int, int> _queuedProgress = {};
  final _confirmedEntries = <int, MediaListEntry>{};
  final _progressWrites = <int, Future<void>>{};
  int? _editingEntryId;
  _ListSort _sort = _ListSort.lastUpdated;
  bool _sortDescending = true;
  bool _privateOnly = false;
  bool _showScrollToTop = false;
  (MediaListCollection?, bool, String, _ListSort, bool, bool)? _listViewKey;
  Map<String, List<MediaListEntry>> _visibleEntries = const {};
  Map<String, int> _statusCounts = const {};

  static const List<String> _statuses = [
    'ALL',
    'CURRENT',
    'PLANNING',
    'COMPLETED',
    'PAUSED',
    'DROPPED',
    'REPEATING',
  ];

  static const Map<String, String> _animeStatusLabels = {
    'ALL': 'All',
    'CURRENT': 'Watching',
    'PLANNING': 'Plan to watch',
    'COMPLETED': 'Completed',
    'PAUSED': 'On hold',
    'DROPPED': 'Dropped',
    'REPEATING': 'Rewatching',
  };

  static const Map<String, String> _mangaStatusLabels = {
    'ALL': 'All',
    'CURRENT': 'Reading',
    'PLANNING': 'Plan to read',
    'COMPLETED': 'Completed',
    'PAUSED': 'On hold',
    'DROPPED': 'Dropped',
    'REPEATING': 'Rereading',
  };

  Map<String, String> get _currentStatusLabels => switch (_activeType) {
    MediaListTabType.anime => _animeStatusLabels,
    MediaListTabType.manga => _mangaStatusLabels,
  };

  MediaListCollection? get _currentCollection => _collectionFor(_activeType);

  MediaListCollection? _collectionFor(MediaListTabType type) => switch (type) {
    MediaListTabType.anime => _animeCollection,
    MediaListTabType.manga => _mangaCollection,
  };

  @override
  void initState() {
    super.initState();
    _activeType = widget.initialType;
    WidgetsBinding.instance.addObserver(this);
    _syncAiringClock(WidgetsBinding.instance.lifecycleState);
    _animeService.progressChanges.addListener(_applyExternalAnimeProgress);

    final defaultTab = _activeType == MediaListTabType.manga
        ? SettingsManager().mangaDefaultTab
        : SettingsManager().animeDefaultTab;
    final initialIndex = _statuses.indexOf(defaultTab);

    _tabController = ThadamTabController(
      length: _statuses.length,
      vsync: this,
      initialIndex: initialIndex != -1 ? initialIndex : 0,
    );
    _tabController.addListener(_updateScrollToTopVisibility);
    for (final status in _statuses) {
      final controller = ScrollController();
      controller.addListener(_updateScrollToTopVisibility);
      _tabScrollControllers[status] = controller;
    }

    if (widget.isActive) {
      unawaited(_fetchActiveList());
    } else if (getIt<AnilistClient>().viewerId case final viewerId?) {
      _startupRestore = _restoreList(_activeType, viewerId, null);
    }
  }

  @override
  void didUpdateWidget(covariant MediaListScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive != oldWidget.isActive) {
      _syncAiringClock(WidgetsBinding.instance.lifecycleState);
    }
    if (widget.isActive && !oldWidget.isActive) {
      unawaited(_fetchActiveList());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _syncAiringClock(state);
    if (state != AppLifecycleState.resumed || !mounted) return;
    setState(() {
      if (_sort == _ListSort.nextRelease) _listViewKey = null;
    });
    if (_animeCollection case final anime?) {
      _checkAiringNotifications(anime);
    }
  }

  void _syncAiringClock(AppLifecycleState? lifecycle) {
    final shouldTick =
        widget.isActive &&
        _activeType == MediaListTabType.anime &&
        (lifecycle == null || lifecycle == AppLifecycleState.resumed);
    if (!shouldTick) {
      _airingTimer?.cancel();
      _airingTimer = null;
    } else if (_airingTimer == null) {
      _airingClock.value++;
      _airingTimer = Timer.periodic(
        const Duration(seconds: 1),
        (_) => _airingClock.value++,
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _airingTimer?.cancel();
    _airingClock.dispose();
    _animeService.progressChanges.removeListener(_applyExternalAnimeProgress);
    for (final timer in _progressTimers.values) {
      timer.cancel();
    }
    _searchCtrl.dispose();
    _searchFocus.dispose();
    _tabController.removeListener(_updateScrollToTopVisibility);
    _tabController.dispose();
    for (final controller in _tabScrollControllers.values) {
      controller.removeListener(_updateScrollToTopVisibility);
      controller.dispose();
    }
    super.dispose();
  }

  ScrollController _scrollControllerFor(String status) =>
      _tabScrollControllers[status]!;

  void _updateScrollToTopVisibility() {
    if (!mounted || _tabController.indexIsChanging) return;
    final controller = _scrollControllerFor(_statuses[_tabController.index]);
    final shouldShow = controller.hasClients && controller.offset > 240;
    if (shouldShow != _showScrollToTop) {
      setState(() => _showScrollToTop = shouldShow);
    }
  }

  Future<void> _scrollToTop() async {
    final controller = _scrollControllerFor(_statuses[_tabController.index]);
    if (!controller.hasClients) return;
    await AppMotion.backToTop(controller);
  }

  void _switchType(MediaListTabType newType) {
    if (_activeType == newType) return;
    setState(() {
      _activeType = newType;
      _error = null;
      final defaultTab = newType == MediaListTabType.manga
          ? SettingsManager().mangaDefaultTab
          : SettingsManager().animeDefaultTab;
      _tabController.index = _statuses
          .indexOf(defaultTab)
          .clamp(0, _statuses.length - 1)
          .toInt();
    });

    _syncAiringClock(WidgetsBinding.instance.lifecycleState);
    unawaited(_refreshList(newType));
  }

  Future<void> _fetchActiveList() => _refreshList(_activeType);

  String? get _lastRefreshLabel {
    final last = _lastRefreshed[_activeType];
    if (last == null) return null;
    final age = DateTime.now().difference(last);
    if (age < _refreshLabelThreshold) return null;
    final elapsed = age.inDays > 0 ? '${age.inDays}d' : '${age.inHours}h';
    return 'Last refreshed $elapsed ago';
  }

  Future<void> _refreshList(MediaListTabType type) {
    if (!mounted) return Future<void>.value();
    final pending = _listRequests[type];
    if (pending != null) return pending;
    final client = getIt<AnilistClient>();
    final viewerId = client.viewerId;
    if (viewerId == null) return Future<void>.value();
    final revision = _listRevisions[type];
    final request = _loadList(type, viewerId, revision).whenComplete(() {
      _listRequests.remove(type);
      if (mounted) setState(() {});
    });
    setState(() {
      if (_activeType == type) _error = null;
      _listRequests[type] = request;
    });
    return request;
  }

  Future<void> _restoreList(
    MediaListTabType type,
    int viewerId,
    int? revision,
  ) async {
    final cached = await _listStore.read(viewerId, type.name.toUpperCase());
    if (cached == null ||
        !mounted ||
        getIt<AnilistClient>().viewerId != viewerId ||
        _listRevisions[type] != revision) {
      return;
    }
    _showCollection(type, cached.collection, cached.refreshedAt);
    if (type == MediaListTabType.anime) {
      _checkAiringNotifications(cached.collection);
    }
  }

  Future<void> _loadList(
    MediaListTabType type,
    int viewerId,
    int? revision, {
    bool retryAfterEdit = true,
  }) async {
    final client = getIt<AnilistClient>();
    final mediaType = type.name.toUpperCase();
    bool isCurrent() => mounted && client.viewerId == viewerId;

    if (_collectionFor(type) == null) {
      if (_startupRestore case final restore?) await restore;
      if (!isCurrent()) return;
      if (_collectionFor(type) == null) {
        await _restoreList(type, viewerId, revision);
        if (!isCurrent()) return;
      }
    }

    final storeRevision = _listStore.revision(viewerId, mediaType);
    try {
      final snapshot = type == MediaListTabType.manga
          ? await _mangaService.fetchMangaList(viewerId)
          : await _animeService.fetchAnimeList(viewerId);
      if (!isCurrent()) return;
      final savedDuringFetch =
          _listStore.revision(viewerId, mediaType) != storeRevision;
      if (savedDuringFetch &&
          _listRevisions[type] == revision &&
          retryAfterEdit) {
        await _loadList(type, viewerId, revision, retryAfterEdit: false);
        return;
      }
      final result = MediaListCollection.fromJson(snapshot);
      if (_listRevisions[type] == revision && !savedDuringFetch) {
        final refreshedAt = DateTime.now();
        _showCollection(type, result, refreshedAt);
        await _listStore.save(
          viewerId,
          mediaType,
          snapshot,
          revisionAtFetch: storeRevision,
          refreshedAt: refreshedAt,
        );
      }
      if (isCurrent() && type == MediaListTabType.anime) {
        _checkAiringNotifications(result);
      }
    } catch (error) {
      if (isCurrent() && _activeType == type && _currentCollection == null) {
        setState(() => _error = error.toString());
      }
    }
  }

  void _checkAiringNotifications(MediaListCollection collection) {
    unawaited(
      getIt<AnimeNotificationService>().checkUpcomingForWatchingAnime(
        collection.entriesForStatus('CURRENT'),
      ),
    );
  }

  void _showCollection(
    MediaListTabType type,
    MediaListCollection collection,
    DateTime? refreshedAt,
  ) {
    setState(() {
      if (refreshedAt != null) _lastRefreshed[type] = refreshedAt;
      if (type == MediaListTabType.manga) {
        _mangaCollection = collection;
      } else {
        _animeCollection = collection;
      }
      if (type == _activeType) _error = null;
    });
  }

  void _toggleSearch() {
    if (_searchOpen) {
      _searchFocus.unfocus();
      _searchCtrl.clear();
      setState(() {
        _searchQuery = '';
        _searchOpen = false;
      });
      return;
    }
    setState(() => _searchOpen = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _searchOpen) _searchFocus.requestFocus();
    });
  }

  void _updateListView() {
    final query = _searchQuery.toLowerCase();
    final settings = SettingsManager();
    final key = (
      _currentCollection,
      _privateOnly,
      query,
      _sort,
      _sortDescending,
      settings.showAdultContent,
    );
    if (key == _listViewKey) return;

    final visible = <String, List<MediaListEntry>>{'ALL': []};
    final counts = <String, int>{'ALL': 0};
    for (final entry
        in _currentCollection?.entriesForStatus('ALL') ??
            const <MediaListEntry>[]) {
      if (_privateOnly && !entry.isPrivate) continue;
      if (!settings.allowsMedia(entry.isAdult)) continue;

      final status = entry.status.toUpperCase();
      counts['ALL'] = counts['ALL']! + 1;
      if (status != 'ALL') {
        counts.update(status, (count) => count + 1, ifAbsent: () => 1);
      }
      if (query.isNotEmpty && !entry.title.toLowerCase().contains(query)) {
        continue;
      }

      visible['ALL']!.add(entry);
      if (status != 'ALL') (visible[status] ??= []).add(entry);
    }

    for (final entries in visible.values) {
      _sortEntries(entries);
    }
    _listViewKey = key;
    _visibleEntries = visible;
    _statusCounts = counts;
  }

  Future<void> _openCustomLists() async {
    final client = getIt<AnilistClient>();
    final viewerId = client.viewerId;
    if (viewerId == null) return;
    _searchFocus.unfocus();
    final revisions = {
      for (final type in MediaListTabType.values)
        type: _listStore.revision(viewerId, type.name.toUpperCase()),
    };
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => CustomListsScreen(
          viewerId: viewerId,
          isAnime: _activeType == MediaListTabType.anime,
          initialCollection: _currentCollection,
        ),
      ),
    );
    if (!mounted || client.viewerId != viewerId) return;
    for (final type in MediaListTabType.values) {
      if (_listStore.revision(viewerId, type.name.toUpperCase()) !=
          revisions[type]) {
        unawaited(_refreshList(type));
      }
    }
  }

  MediaListTabType _typeOf(MediaListEntry entry) =>
      entry.type == 'MANGA' ? MediaListTabType.manga : MediaListTabType.anime;

  MediaListEntry? _listedEntry(MediaListEntry entry) {
    final collection = _typeOf(entry) == MediaListTabType.manga
        ? _mangaCollection
        : _animeCollection;
    for (final list in collection?.lists ?? const <MediaList>[]) {
      for (final current in list.entries) {
        if (current.id == entry.id) return current;
      }
    }
    return null;
  }

  void _replaceEntry(
    MediaListEntry entry,
    MediaListEntry? replacement, {
    Set<String>? customLists,
  }) {
    final type = _typeOf(entry);
    final collection = type == MediaListTabType.manga
        ? _mangaCollection
        : _animeCollection;
    if (collection == null) return;
    final updated = MediaListCollection(
      lists: [
        for (final list in collection.lists)
          MediaList(
            name: list.name,
            status: list.status,
            isCustomList: list.isCustomList,
            entries: [
              for (final current in list.entries)
                if (current.id != entry.id)
                  current
                else if (replacement != null &&
                    (!list.isCustomList ||
                        customLists == null ||
                        customLists.contains(list.name)))
                  replacement,
              if (replacement != null &&
                  list.isCustomList &&
                  customLists?.contains(list.name) == true &&
                  !list.entries.any((current) => current.id == entry.id))
                replacement,
            ],
          ),
      ],
    );
    setState(() {
      _listRevisions.update(type, (value) => value + 1, ifAbsent: () => 1);
      if (type == MediaListTabType.manga) {
        _mangaCollection = updated;
      } else {
        _animeCollection = updated;
      }
    });
  }

  void _applyExternalAnimeProgress() {
    final change = _animeService.progressChanges.value;
    if (change == null ||
        change.viewerId != getIt<AnilistClient>().viewerId ||
        _progressWrites.containsKey(change.entryId) ||
        _queuedProgress.containsKey(change.entryId)) {
      return;
    }
    final entry = _animeCollection
        ?.entriesForStatus('ALL')
        .where((entry) => entry.id == change.entryId)
        .firstOrNull;
    if (entry != null) {
      _replaceEntry(entry, entry.copyWith(saved: change.saved));
    }
  }

  void _showProgressToast(MediaListEntry entry, int progress) {
    final unit = _typeOf(entry) == MediaListTabType.manga
        ? 'Chapter'
        : 'Episode';
    ScaffoldMessenger.of(context).showSnackBar(
      ThadamSnackBar(
        content: Text('${entry.title} · $unit $progress updated'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _incrementProgress(MediaListEntry entry) {
    if (_editingEntryId == entry.id) return;
    final accountId = getIt<AuthService>().currentAccount?.id;
    if (accountId == null) return;
    entry = _listedEntry(entry) ?? entry;
    final isManga = _typeOf(entry) == MediaListTabType.manga;
    final total = entry.type == 'MOVIE'
        ? 1
        : (entry.type == 'ANIME' || entry.type == 'SHOW'
              ? entry.episodes
              : entry.chapters);

    if (total != null && entry.progress >= total) return;
    final nextProgress = entry.progress + 1;
    final completed = total != null && nextProgress >= total;
    _confirmedEntries.putIfAbsent(entry.id, () => entry);

    _replaceEntry(
      entry,
      entry.copyWith(
        progress: nextProgress,
        status: completed ? 'COMPLETED' : null,
        updatedAt: DateTime.now().millisecondsSinceEpoch ~/ 1000,
      ),
    );

    _queuedProgress[entry.id] = nextProgress;
    _progressTimers.remove(entry.id)?.cancel();
    _progressTimers[entry.id] = Timer(const Duration(milliseconds: 450), () {
      final previous = _progressWrites[entry.id];
      final write = _writeProgress(entry, accountId, total, isManga, previous);
      _progressWrites[entry.id] = write;
      unawaited(
        write.whenComplete(() {
          if (identical(_progressWrites[entry.id], write)) {
            _progressWrites.remove(entry.id);
            if (!_queuedProgress.containsKey(entry.id)) {
              _confirmedEntries.remove(entry.id);
            }
          }
        }),
      );
    });
  }

  Future<void> _writeProgress(
    MediaListEntry entry,
    int accountId,
    int? total,
    bool isManga,
    Future<void>? previous,
  ) async {
    final progress = _queuedProgress.remove(entry.id);
    _progressTimers.remove(entry.id);
    if (previous != null) await previous;
    if (progress == null ||
        accountId != getIt<AuthService>().currentAccount?.id) {
      return;
    }
    final completedUpdate = total != null && progress >= total;
    final Map<String, dynamic> saved;
    try {
      saved = isManga
          ? await _mangaService.updateProgress(
              entryId: entry.id,
              progress: progress,
              status: completedUpdate ? 'COMPLETED' : null,
            )
          : await _animeService.updateProgress(
              entryId: entry.id,
              progress: progress,
              status: completedUpdate ? 'COMPLETED' : null,
            );
    } catch (error) {
      if (!mounted || accountId != getIt<AnilistClient>().viewerId) return;
      // A newer tap may already be queued while this request is in flight.
      if (_listedEntry(entry)?.progress != progress) return;
      final confirmed = _confirmedEntries[entry.id];
      if (confirmed != null) _replaceEntry(entry, confirmed);
      final reason = error is AnilistException
          ? error.message
          : 'Please try again.';
      ScaffoldMessenger.of(context).showSnackBar(
        ThadamSnackBar(
          content: Text('Could not update ${entry.title}. $reason'),
        ),
      );
      unawaited(_refreshList(_typeOf(entry)));
      return;
    }

    if (!mounted || accountId != getIt<AnilistClient>().viewerId) return;
    final confirmed = (_confirmedEntries[entry.id] ?? entry).copyWith(
      saved: saved,
    );
    _confirmedEntries[entry.id] = confirmed;
    if (_listedEntry(entry)?.progress == progress) {
      _replaceEntry(entry, confirmed);
      if (confirmed.progress == progress) SoundPlayer.listProgress();
      if (completedUpdate && confirmed.status == 'COMPLETED') {
        showThadamConfetti(context);
      }
      _showProgressToast(entry, confirmed.progress);
    }
  }

  Future<void> _openEntryEditor(MediaListEntry entry) async {
    if (_editingEntryId != null) return;
    final client = getIt<AnilistClient>();
    final viewerId = client.viewerId;
    if (viewerId == null) return;
    _editingEntryId = entry.id;
    try {
      await _progressWrites[entry.id];
      if (!mounted || client.viewerId != viewerId) return;
      final data = await client.query(
        r'''query EntryForEditing($id: Int!) {
          Media(id: $id) {
            duration
            startDate { year month day }
            mediaListEntry {
              id status score progress progressVolumes repeat private notes
              startedAt { year month day }
              completedAt { year month day }
            }
          }
        }''',
        variables: {'id': entry.mediaId},
      );
      if (!mounted || client.viewerId != viewerId) return;
      final media = data['Media'] as Map<String, dynamic>?;
      final existingEntry = media?['mediaListEntry'] as Map<String, dynamic>?;
      if (existingEntry == null) {
        throw StateError('AniList did not return this list entry.');
      }
      _searchFocus.unfocus();
      await showModalBottomSheet<void>(
        context: context,
        sheetAnimationStyle: context.thadamAnimationStyle,
        isScrollControlled: true,
        enableDrag: false,
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .94,
        ),
        useSafeArea: true,
        backgroundColor: Colors.transparent,
        builder: (_) => ListEntryEditor(
          mediaId: entry.mediaId,
          title: entry.title,
          coverUrl: entry.coverImage,
          isAdult: entry.isAdult,
          isAnime: entry.type == 'ANIME',
          existingEntry: existingEntry,
          releaseDate: media?['startDate'] as Map<String, dynamic>?,
          episodeDuration: media?['duration'] as int?,
          maxEpisodes: entry.episodes,
          maxChapters: entry.chapters,
          maxVolumes: entry.volumes,
          onSaved: (saved) {
            if (!mounted || client.viewerId != viewerId) return;
            if (saved?['status'] == 'COMPLETED' &&
                existingEntry['status'] != 'COMPLETED') {
              showThadamConfetti(context);
            }
            _replaceEntry(
              entry,
              saved == null ? null : entry.copyWith(saved: saved),
              customLists: saved?['customLists'] is Map
                  ? enabledCustomLists(saved!['customLists'])
                  : null,
            );
            final progress = saved?['progress'] as int?;
            if (progress != null && progress != existingEntry['progress']) {
              _showProgressToast(entry, progress);
            }
          },
        ),
      );
    } catch (_) {
      if (!mounted || client.viewerId != viewerId) return;
      ScaffoldMessenger.of(context).showSnackBar(
        ThadamSnackBar(
          content: Text('Could not open the entry for ${entry.title}'),
        ),
      );
    } finally {
      _editingEntryId = null;
    }
  }

  Future<void> _chooseStatus(MediaListEntry entry) async {
    final client = getIt<AnilistClient>();
    final viewerId = client.viewerId;
    if (viewerId == null || _editingEntryId == entry.id) return;
    final selected = await showModalBottomSheet<String>(
      context: context,
      sheetAnimationStyle: context.thadamAnimationStyle,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        final colors = sheetContext.thadamColors;
        return Container(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Change status',
                style: AppTypography.display(color: colors.text, fontSize: 18),
              ),
              const SizedBox(height: 12),
              ..._statuses
                  .where((status) => status != 'ALL')
                  .map(
                    (status) => ListTile(
                      leading: Icon(
                        _statusIcon(status),
                        color: colors.forStatus(status),
                      ),
                      title: Text(
                        _currentStatusLabels[status] ?? status,
                        style: AppTypography.sans(
                          color: colors.text,
                          fontSize: 15,
                        ),
                      ),
                      trailing: entry.status == status
                          ? Icon(LucideIcons.check, color: colors.accent)
                          : null,
                      onTap: () => Navigator.pop(sheetContext, status),
                    ),
                  ),
            ],
          ),
        );
      },
    );
    if (selected == null || selected == entry.status) return;

    try {
      await _progressWrites[entry.id];
      if (!mounted ||
          client.viewerId != viewerId ||
          _editingEntryId == entry.id) {
        return;
      }
      final saved = _typeOf(entry) == MediaListTabType.manga
          ? await _mangaService.updateStatus(
              entryId: entry.id,
              status: selected,
            )
          : await _animeService.updateStatus(
              entryId: entry.id,
              status: selected,
            );
      if (mounted && client.viewerId == viewerId) {
        if (_listedEntry(entry) case final current?) {
          _replaceEntry(entry, current.copyWith(saved: saved));
          final progress = saved['progress'] as int? ?? current.progress;
          if (progress != current.progress) {
            _showProgressToast(entry, progress);
            return;
          }
        }
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(ThadamSnackBar(content: Text('Updated ${entry.title}')));
      }
    } catch (_) {
      if (mounted && client.viewerId == viewerId) {
        ScaffoldMessenger.of(context).showSnackBar(
          ThadamSnackBar(content: Text('Could not update ${entry.title}')),
        );
      }
    }
  }

  IconData _statusIcon(String status) => switch (status) {
    'ALL' => LucideIcons.list,
    'CURRENT' =>
      _activeType == MediaListTabType.manga
          ? LucideIcons.book_open
          : LucideIcons.play,
    'PLANNING' => LucideIcons.clock,
    'COMPLETED' => LucideIcons.circle_check,
    'PAUSED' => LucideIcons.pause,
    'DROPPED' => LucideIcons.x,
    'REPEATING' => LucideIcons.repeat_2,
    _ => LucideIcons.list,
  };

  void _sortEntries(List<MediaListEntry> entries) {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    int nextRelease(MediaListEntry entry) {
      final next = entry.nextAiringEpisode;
      if (next == null) return 1 << 30;
      final at = next.airingAt;
      if (at == null) return next.timeUntilAiring;
      return at > now ? at - now : 1 << 30;
    }

    int compare(MediaListEntry a, MediaListEntry b) => switch (_sort) {
      _ListSort.lastUpdated => a.updatedAt.compareTo(b.updatedAt),
      _ListSort.recentlyCompleted => (a.completedAt ?? 0).compareTo(
        b.completedAt ?? 0,
      ),
      _ListSort.releaseDate => (a.releaseYear ?? 0).compareTo(
        b.releaseYear ?? 0,
      ),
      _ListSort.nextRelease => nextRelease(b).compareTo(nextRelease(a)),
      _ListSort.title => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
      _ListSort.score => a.score.compareTo(b.score),
      _ListSort.progress => a.progress.compareTo(b.progress),
    };
    entries.sort((a, b) => _sortDescending ? -compare(a, b) : compare(a, b));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([SettingsManager(), getIt<AuthService>()]),
      builder: (context, _) {
        final colors = context.thadamColors;
        final settings = SettingsManager();
        final activeProvider = settings.activeProvider;

        _updateListView();
        final isLoggedIn = getIt<AuthService>().isLoggedInFor(
          activeProvider.name,
        );

        final preferredStyle = _activeType == MediaListTabType.manga
            ? settings.resolvedMangaListStyle
            : settings.resolvedAnimeListStyle;
        final grid =
            (colors.minimal ? _minimalGridView : _gridView) ??
            preferredStyle.isGrid;
        final style = grid == preferredStyle.isGrid
            ? preferredStyle
            : (grid ? AppListStyle.compactGrid : AppListStyle.compact);
        final searchHeight =
            50.0 +
            (MediaQuery.textScalerOf(context).scale(14) - 14).clamp(0.0, 30.0);

        return Scaffold(
          backgroundColor: colors.background,
          floatingActionButton: ListBackToTopButton(
            visible: _showScrollToTop,
            onPressed: _scrollToTop,
            heroTag: 'my-list-scroll-top',
          ),
          floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
          appBar: AppBar(
            backgroundColor: colors.background,
            surfaceTintColor: Colors.transparent,
            automaticallyImplyLeading: false,
            toolbarHeight: colors.minimal ? 64 : 76,
            titleSpacing: 16,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const AccountPageTitle('My List'),
                const SizedBox(height: 3),
                Text(
                  [
                    '${_statusCounts['ALL'] ?? 0} titles',
                    if (_lastRefreshLabel case final label?) label,
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.sans(
                    color: colors.textMuted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: _searchOpen ? 'Close search' : 'Search your list',
                icon: Icon(
                  _searchOpen ? LucideIcons.x : LucideIcons.search,
                  size: 19,
                  color: colors.textMuted,
                ),
                onPressed: _toggleSearch,
              ),
              IconButton(
                tooltip: 'Custom Lists',
                icon: Icon(LucideIcons.list, size: 19, color: colors.textMuted),
                onPressed: isLoggedIn ? _openCustomLists : null,
              ),
              PopupMenuButton<String>(
                tooltip: 'Filter and sort',
                icon: Icon(
                  LucideIcons.sliders_horizontal,
                  size: 19,
                  color: _privateOnly ? colors.accent : colors.textMuted,
                ),
                color: colors.surface,
                onSelected: (value) => setState(() {
                  if (value == 'private') {
                    _privateOnly = !_privateOnly;
                    return;
                  }
                  if (value == 'direction') {
                    _sortDescending = !_sortDescending;
                    return;
                  }
                  _sort = _ListSort.values.byName(value);
                  _sortDescending = _sort != _ListSort.title;
                }),
                itemBuilder: (_) => [
                  PopupMenuItem<String>(
                    value: 'private',
                    child: Row(
                      children: [
                        Icon(
                          LucideIcons.lock,
                          size: 16,
                          color: _privateOnly
                              ? colors.accent
                              : colors.textMuted,
                        ),
                        const SizedBox(width: 10),
                        Expanded(child: Text('Private entries only')),
                        Text(
                          _privateOnly ? 'On' : 'Off',
                          style: TextStyle(color: colors.accent),
                        ),
                      ],
                    ),
                  ),
                  const PopupMenuDivider(),
                  for (final sort in _ListSort.values)
                    PopupMenuItem<String>(
                      value: sort.name,
                      child: Row(
                        children: [
                          Icon(
                            _sortIcon(sort),
                            size: 16,
                            color: _sort == sort
                                ? colors.accent
                                : colors.textMuted,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            _sortLabel(sort),
                            style: TextStyle(
                              color: _sort == sort
                                  ? colors.accent
                                  : colors.text,
                            ),
                          ),
                        ],
                      ),
                    ),
                  const PopupMenuDivider(),
                  PopupMenuItem<String>(
                    value: 'direction',
                    child: Text(
                      _sortDescending
                          ? 'Direction: Descending'
                          : 'Direction: Ascending',
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 8),
            ],
            bottom: PreferredSize(
              preferredSize: Size.fromHeight(
                56 +
                    ThadamIconToggle.height +
                    (_searchOpen ? 10 + searchHeight : 0),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        ThadamIconToggle(
                          first: (LucideIcons.layout_grid, 'Grid view'),
                          second: (LucideIcons.list, 'List view'),
                          firstSelected: grid,
                          onChanged: (value) => setState(() {
                            if (colors.minimal) {
                              _minimalGridView = value;
                            } else {
                              _gridView = value;
                            }
                          }),
                        ),
                        ThadamIconToggle(
                          first: (LucideIcons.clapperboard, 'Anime'),
                          second: (LucideIcons.book_open, 'Manga'),
                          firstSelected: _activeType == MediaListTabType.anime,
                          onChanged: (anime) => _switchType(
                            anime
                                ? MediaListTabType.anime
                                : MediaListTabType.manga,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_searchOpen)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                      child: SizedBox(
                        height: searchHeight,
                        child: ThadamSearchField(
                          controller: _searchCtrl,
                          focusNode: _searchFocus,
                          hint: _activeType == MediaListTabType.anime
                              ? 'Search your anime...'
                              : 'Search your manga...',
                          onChanged: (value) =>
                              setState(() => _searchQuery = value.trim()),
                          onClear: _searchCtrl.text.isEmpty
                              ? null
                              : () {
                                  _searchCtrl.clear();
                                  setState(() => _searchQuery = '');
                                },
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 0, 8),
                    child: ThadamListTabBar(
                      controller: _tabController,
                      statuses: _statuses,
                      statusLabels: _currentStatusLabels,
                      counts: _statusCounts,
                    ),
                  ),
                ],
              ),
            ),
          ),
          body: !isLoggedIn
              ? _buildNotLoggedIn(colors)
              : _listRequests.containsKey(_activeType) &&
                    _currentCollection == null
              ? _buildShimmer(colors, style)
              : _error != null
              ? _buildError(colors)
              : TabBarView(
                  controller: _tabController,
                  physics: const PageScrollPhysics(),
                  children: _statuses.map((status) {
                    final entries =
                        _visibleEntries[status] ?? const <MediaListEntry>[];
                    if (entries.isEmpty) {
                      return ThadamRefreshIndicator(
                        onRefresh: _fetchActiveList,
                        child: ListView(
                          controller: _scrollControllerFor(status),
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: EdgeInsets.only(
                            bottom: context.bottomBarPadding,
                          ),
                          children: [
                            SizedBox(
                              height: MediaQuery.of(context).size.height * 0.25,
                            ),
                            _buildEmpty(colors, status),
                          ],
                        ),
                      );
                    }
                    return ThadamRefreshIndicator(
                      onRefresh: _fetchActiveList,
                      child: _buildEntriesList(
                        entries,
                        style,
                        _scrollControllerFor(status),
                        status,
                      ),
                    );
                  }).toList(),
                ),
        );
      },
    );
  }

  Widget _buildEntriesList(
    List<MediaListEntry> entries,
    AppListStyle style,
    ScrollController scrollController,
    String status,
  ) {
    final bottomPad = context.bottomBarPadding;

    if (style.isGrid) {
      final cols = _activeType == MediaListTabType.manga
          ? SettingsManager().resolvedMangaGridColumnCount
          : SettingsManager().resolvedAnimeGridColumnCount;

      return GridView.builder(
        controller: scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(12, 12, 12, bottomPad),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: cols > 0 ? cols : 3,
          crossAxisSpacing: 8,
          mainAxisSpacing: 12,
          childAspectRatio: style == AppListStyle.coverOnlyGrid ? 0.68 : 0.52,
        ),
        itemCount: entries.length,
        itemBuilder: (context, index) =>
            _entryCard(entries[index], style, status),
      );
    }

    return ListView.builder(
      controller: scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(0, 4, 0, bottomPad),
      itemCount: entries.length,
      itemBuilder: (context, index) =>
          _entryCard(entries[index], style, status),
    );
  }

  Widget _entryCard(MediaListEntry entry, AppListStyle style, String status) {
    final viewerId = getIt<AnilistClient>().viewerId;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final coverTag = reduceMotion || entry.coverImage.isEmpty
        ? null
        : ValueKey('my-list-cover-${_activeType.name}-$status-${entry.id}');
    return MediaListCard(
      key: ValueKey(entry.id),
      entry: entry,
      style: style,
      showAiredProgress: true,
      airingClock: _airingClock,
      coverHeroTag: coverTag,
      onLongPress: () => _openEntryEditor(entry),
      onTap: () async {
        final type = _typeOf(entry);
        final mediaType = type.name.toUpperCase();
        final revision = viewerId == null
            ? null
            : _listStore.revision(viewerId, mediaType);
        await Navigator.push(
          context,
          PageRouteBuilder<void>(
            transitionDuration: reduceMotion ? Duration.zero : AppMotion.slow,
            reverseTransitionDuration: reduceMotion
                ? Duration.zero
                : AppMotion.base,
            pageBuilder: (_, _, _) => MediaDetailScreen(
              mediaId: entry.mediaId,
              coverHeroTag: coverTag,
              initialProgress: (
                viewerId: viewerId,
                status: entry.status,
                progress: entry.progress,
                volumes: entry.progressVolumes,
              ),
              initialItem: MediaItem(
                id: entry.mediaId,
                title: entry.title,
                coverImage: entry.coverImage,
                isAdult: entry.isAdult,
                bannerImage: entry.bannerImage,
                type: entry.type,
                status: entry.mediaStatus,
                episodes: entry.episodes,
                chapters: entry.chapters,
              ),
            ),
            transitionsBuilder: (_, animation, _, child) {
              if (reduceMotion) return child;
              final motion = animation.drive(
                CurveTween(curve: AppMotion.enter),
              );
              return Stack(
                fit: StackFit.expand,
                children: [
                  IgnorePointer(
                    child: AnimatedBuilder(
                      animation: motion,
                      builder: (_, _) => ColoredBox(
                        color: Colors.black.withValues(
                          alpha: motion.value * 0.18,
                        ),
                      ),
                    ),
                  ),
                  SlideTransition(
                    position: motion.drive(
                      Tween(begin: const Offset(0, 0.055), end: Offset.zero),
                    ),
                    child: FadeTransition(opacity: motion, child: child),
                  ),
                ],
              );
            },
          ),
        );
        if (mounted &&
            viewerId != null &&
            getIt<AnilistClient>().viewerId == viewerId &&
            _listStore.revision(viewerId, mediaType) != revision) {
          unawaited(_refreshList(type));
        }
      },
      onIncrement: style.isGrid ? null : () => _incrementProgress(entry),
      onStatusSelect: style.isGrid ? null : () => _chooseStatus(entry),
    );
  }

  String _sortLabel(_ListSort sort) => switch (sort) {
    _ListSort.lastUpdated => 'Last updated',
    _ListSort.recentlyCompleted => 'Recently completed',
    _ListSort.releaseDate => 'Release date',
    _ListSort.nextRelease => 'Next release',
    _ListSort.title => 'Title A-Z',
    _ListSort.score => 'Score',
    _ListSort.progress => 'Progress',
  };

  IconData _sortIcon(_ListSort sort) => switch (sort) {
    _ListSort.lastUpdated => LucideIcons.clock_3,
    _ListSort.recentlyCompleted => LucideIcons.circle_check,
    _ListSort.releaseDate => LucideIcons.calendar_days,
    _ListSort.nextRelease => LucideIcons.timer,
    _ListSort.title => LucideIcons.arrow_down_a_z,
    _ListSort.score => LucideIcons.star,
    _ListSort.progress => LucideIcons.chart_no_axes_column,
  };

  Widget _buildNotLoggedIn(ThadamColors colors) {
    final activeProvider = SettingsManager().activeProvider;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: colors.surfaceRaised,
                shape: BoxShape.circle,
              ),
              child: Icon(activeProvider.icon, size: 34, color: colors.accent),
            ),
            const SizedBox(height: 18),
            Text(
              'NO ${activeProvider.displayName.toUpperCase()} ACCOUNT',
              style: AppTypography.display(
                color: colors.text,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Connect your ${activeProvider.displayName} account in Settings to sync and track your library.',
              textAlign: TextAlign.center,
              style: AppTypography.sans(
                color: colors.textMuted,
                fontSize: 13,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const AccountsSettingsScreen(),
                  ),
                ).then((_) => _fetchActiveList());
              },
              child: Text(
                'CONNECT ${activeProvider.displayName.toUpperCase()}',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmpty(ThadamColors colors, String status) {
    final label = _currentStatusLabels[status] ?? status;
    final typeName = switch (_activeType) {
      MediaListTabType.anime => 'ANIME',
      MediaListTabType.manga => 'MANGA',
    };

    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            LucideIcons.inbox,
            size: 37,
            color: colors.textMuted.withValues(alpha: 0.6),
          ),
          const SizedBox(height: 10),
          Text(
            'NO $typeName IN ${label.toUpperCase()}',
            style: AppTypography.display(
              color: colors.textMuted,
              fontSize: 13,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildShimmer(ThadamColors colors, AppListStyle style) {
    if (style.isGrid) {
      final cols = _activeType == MediaListTabType.manga
          ? SettingsManager().resolvedMangaGridColumnCount
          : SettingsManager().resolvedAnimeGridColumnCount;
      final crossCount = cols > 0 ? cols : 3;

      return GridView.builder(
        padding: EdgeInsets.fromLTRB(16, 16, 16, context.bottomBarPadding),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: crossCount,
          crossAxisSpacing: 10,
          mainAxisSpacing: 16,
          childAspectRatio: style == AppListStyle.coverOnlyGrid ? 0.68 : 0.52,
        ),
        itemCount: crossCount * 3,
        itemBuilder: (_, __) => Shimmer.fromColors(
          enabled: !colors.minimal,
          baseColor: colors.surfaceRaised,
          highlightColor: colors.surface,
          child: Container(
            decoration: BoxDecoration(
              color: colors.surfaceRaised,
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
      );
    } else {
      final rowHeight = style == AppListStyle.comfortable
          ? 110.0
          : style == AppListStyle.compact
          ? 94.0
          : 66.0;

      return ListView.builder(
        padding: EdgeInsets.fromLTRB(0, 8, 0, context.bottomBarPadding),
        itemCount: 8,
        itemBuilder: (_, __) => Shimmer.fromColors(
          enabled: !colors.minimal,
          baseColor: colors.surfaceRaised,
          highlightColor: colors.surface,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              children: [
                Container(
                  width: 4,
                  height: rowHeight - 8,
                  decoration: BoxDecoration(
                    color: colors.surfaceRaised,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: style == AppListStyle.comfortable
                      ? 68
                      : style == AppListStyle.compact
                      ? 56
                      : 40,
                  height: rowHeight - 8,
                  decoration: BoxDecoration(
                    color: colors.surfaceRaised,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        height: 13,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: colors.surfaceRaised,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      if (style != AppListStyle.minimalList) ...[
                        const SizedBox(height: 8),
                        Container(
                          height: 10,
                          width: 120,
                          decoration: BoxDecoration(
                            color: colors.surfaceRaised,
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
  }

  Widget _buildError(ThadamColors colors) {
    final typeName = switch (_activeType) {
      MediaListTabType.anime => 'anime',
      MediaListTabType.manga => 'manga',
    };

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              LucideIcons.circle_exclamation_point,
              size: 37,
              color: colors.error,
            ),
            const SizedBox(height: 14),
            Text(
              'FAILED TO LOAD ${typeName.toUpperCase()}',
              style: AppTypography.sans(
                color: colors.text,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _error ?? '',
              textAlign: TextAlign.center,
              style: AppTypography.sans(color: colors.textMuted, fontSize: 12),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _fetchActiveList,
              child: const Text('RETRY'),
            ),
          ],
        ),
      ),
    );
  }
}
