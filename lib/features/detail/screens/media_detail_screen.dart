import 'package:thadam/core/motion/app_motion.dart';
import 'package:thadam/features/detail/widgets/detail_content.dart';
import 'package:thadam/features/detail/widgets/statistics_panels.dart';
import 'package:thadam/features/detail/widgets/detail_header.dart';
import 'dart:async';

import 'package:thadam/features/detail/widgets/list_entry_editor.dart';
import 'package:thadam/core/widgets/design/thadam_outline_chip.dart';
import 'package:thadam/core/widgets/thadam_snack_bar.dart';
import 'package:thadam/features/detail/widgets/entity_details.dart';
import 'package:thadam/features/detail/widgets/manga_publication_sliver.dart';
import 'package:thadam/features/browse/models/browse_models.dart';
import 'package:thadam/features/browse/screens/browse_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:share_plus/share_plus.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/theme/app_typography.dart';
import 'package:thadam/core/constants/app_constants.dart';
import 'package:thadam/core/di/service_locator.dart';
import 'package:thadam/core/network/anilist_client.dart';
import 'package:thadam/core/settings/settings_enums.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/core/widgets/design/thadam_refresh_indicator.dart';
import 'package:thadam/core/widgets/design/thadam_spinner.dart';
import 'package:thadam/core/widgets/design/thadam_confetti.dart';
import 'package:thadam/features/auth/services/auth_service.dart';
import 'package:thadam/features/detail/models/anime_episode.dart';
import 'package:thadam/features/detail/models/upcoming_anime_episode.dart';
import 'package:thadam/features/detail/services/anime_episode_service.dart';
import 'package:thadam/features/home/models/home_models.dart';
import 'package:thadam/features/bookmarks/models/bookmark.dart';
import 'package:thadam/features/bookmarks/widgets/bookmark_button.dart';

class MediaDetailScreen extends StatefulWidget {
  final int mediaId;
  final MediaItem? initialItem;
  final Object? coverHeroTag;
  final ({int? viewerId, String status, int progress, int? volumes})?
  initialProgress;

  const MediaDetailScreen({
    super.key,
    required this.mediaId,
    this.initialItem,
    this.coverHeroTag,
    this.initialProgress,
  });

  @override
  State<MediaDetailScreen> createState() => _MediaDetailScreenState();
}

class _MediaDetailScreenState extends State<MediaDetailScreen>
    with TickerProviderStateMixin, EpisodeLayout<MediaDetailScreen> {
  final AnilistClient _client = getIt<AnilistClient>();
  final AnimeEpisodeService _episodeService = getIt<AnimeEpisodeService>();
  final _openingReady = Completer<void>();
  Animation<double>? _openingAnimation;
  int _detailRequest = 0;
  Map<String, dynamic>? _media;
  Map<String, dynamic>? _listEntry;
  int? _entryViewerId;
  int? _observedViewerId;
  final _activity = <Map<String, dynamic>>[];
  int? _activityViewerId;
  int _activityPage = 0;
  int _activityRequest = 0;
  bool _activityLoading = false;
  bool _activityHasNextPage = false;
  bool? _failedActivityAppend;
  List<AnimeEpisode> _episodeData = const [];
  Map<String, dynamic>? _episodeSource;
  Map<String, dynamic>? _requestedEpisodeSource;
  UpcomingAnimeEpisode? _upcomingEpisode;
  String? _episodeProvider;
  bool _loading = true;
  bool _episodesLoading = false;
  String? _error;
  String? _episodesError;
  String _activeTab = 'Details';
  bool _isDescriptionExpanded = false;
  bool _charactersAsGrid = false;
  bool _relationsAsGrid = true;
  late TabController _detailTabController;

  bool get _isAnime => (_media?['type'] ?? widget.initialItem?.type) == 'ANIME';
  bool get _isManga => (_media?['type'] ?? widget.initialItem?.type) == 'MANGA';

  List<String> get _tabs => [
    'Details',
    if (_isAnime) 'Episodes',
    if (_isManga) 'Publication',
    'Characters',
    'Related',
    'Stats',
    'Reviews',
    'Activity',
  ];

  static const String _detailQuery = r'''
  query MediaDetail($id: Int) {
    Media(id: $id) {
      id
      idMal
      title { romaji english native }
      coverImage { extraLarge large }
      bannerImage
      type
      format
      status
      source
      countryOfOrigin
      hashtag
      startDate { year month day }
      endDate { year month day }
      episodes
      chapters
      volumes
      duration
      season
      seasonYear
      averageScore
      meanScore
      popularity
      favourites
      isFavourite
      isAdult
      genres
      synonyms
      tags { name rank isMediaSpoiler }
      description
      siteUrl
      externalLinks { site url icon color type }
      nextAiringEpisode { episode timeUntilAiring airingAt }
      streamingEpisodes { title thumbnail url site }
      airingSchedule(page: 1, perPage: 25) {
        nodes { episode airingAt timeUntilAiring }
      }
      stats {
        scoreDistribution { score amount }
        statusDistribution { status amount }
      }
      reviews(page: 1, perPage: 10, sort: RATING_DESC) {
        nodes {
          id
          summary
          body(asHtml: false)
          rating
          ratingAmount
          user { name avatar { medium } }
          siteUrl
        }
      }
      studios(isMain: true) { nodes { id name siteUrl } }
      staff(perPage: 16) { nodes { id name { full } image { medium } primaryOccupations } }
      characters(perPage: 8, sort: ROLE) {
        edges {
          role
          node {
            id
            isFavourite
            name { full }
            image { medium }
          }
          voiceActors {
            id
            name { full }
            image { medium }
          }
        }
      }
      relations {
        edges {
          relationType
          node {
            id
            title { romaji english native }
            coverImage { medium }
            isAdult
            type
            format
          }
        }
      }
      mediaListEntry {
        id
        status
        score
        progress
        progressVolumes
        repeat
        private
        notes
        startedAt { year month day }
        completedAt { year month day }
      }
    }
  }
  ''';

  @override
  void initState() {
    super.initState();
    _observedViewerId = _client.viewerId;
    final progress = widget.initialProgress;
    if (progress != null &&
        _observedViewerId != null &&
        progress.viewerId == _observedViewerId) {
      _listEntry = {
        'status': progress.status,
        'progress': progress.progress,
        'progressVolumes': progress.volumes,
      };
      _entryViewerId = _observedViewerId;
    }
    getIt<AuthService>().addListener(_onViewerChanged);
    _detailTabController = ThadamTabController(
      length: _tabs.length,
      vsync: this,
    );
    _detailTabController.addListener(_onTabChanged);
    _fetchDetails();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_openingReady.isCompleted || _openingAnimation != null) return;
    final route = ModalRoute.of(context);
    final animation = route?.animation;
    if (animation == null) {
      _finishOpening();
      return;
    }

    _openingAnimation = animation;
    if (route!.offstage) {
      // Hero layout briefly reports a completed route while it measures the cover.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && identical(_openingAnimation, animation)) {
          _listenForOpening(animation);
        }
      });
      return;
    }
    _listenForOpening(animation);
  }

  void _listenForOpening(Animation<double> animation) {
    if (animation.isCompleted || animation.isDismissed) {
      _finishOpening();
    } else {
      animation.addStatusListener(_onOpeningStatus);
    }
  }

  void _onOpeningStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed ||
        status == AnimationStatus.dismissed) {
      _finishOpening();
    }
  }

  void _finishOpening() {
    _openingAnimation?.removeStatusListener(_onOpeningStatus);
    _openingAnimation = null;
    if (!_openingReady.isCompleted) _openingReady.complete();
  }

  @override
  void dispose() {
    _detailRequest++;
    _finishOpening();
    getIt<AuthService>().removeListener(_onViewerChanged);
    _detailTabController.removeListener(_onTabChanged);
    _detailTabController.dispose();
    super.dispose();
  }

  void _onViewerChanged() {
    final viewerId = _client.viewerId;
    if (viewerId == _observedViewerId) return;
    setState(() {
      _observedViewerId = viewerId;
      _entryViewerId = null;
      _listEntry = null;
      _invalidateActivity();
    });
    _fetchDetails();
    if (viewerId != null && _activeTab == 'Activity') _loadActivity();
  }

  void _invalidateActivity() {
    _activityRequest++;
    _activityViewerId = null;
    _activityLoading = false;
    _activityPage = 0;
    _activityHasNextPage = false;
    _failedActivityAppend = null;
    _activity.clear();
  }

  Future<void> _fetchDetails() async {
    final request = ++_detailRequest;
    setState(() {
      _loading = true;
      _error = null;
    });

    final viewerId = _client.viewerId;
    bool isCurrent() =>
        mounted && request == _detailRequest && _client.viewerId == viewerId;

    try {
      final res = await _client.query(
        _detailQuery,
        variables: {'id': widget.mediaId},
      );
      final m = res['Media'] as Map<String, dynamic>?;
      if (m == null) throw StateError('AniList did not return this title.');
      await _openingReady.future;
      if (!isCurrent()) return;
      setState(() {
        _media = m;
        _listEntry = m['mediaListEntry'] as Map<String, dynamic>?;
        _entryViewerId = viewerId;
        _episodeSource = m['type'] == 'ANIME' ? m : null;
        _upcomingEpisode = _episodeSource == null
            ? null
            : _episodeService.getUpcomingEpisode(
                mediaId: widget.mediaId,
                seriesTitle: _titleFrom(m['title'] as Map<String, dynamic>?),
                nextAiringEpisode:
                    m['nextAiringEpisode'] as Map<String, dynamic>?,
              );
        if (!_tabs.contains(_activeTab)) {
          _activeTab = 'Details';
        }
        _loading = false;
      });
      _syncDetailTabs();
      if (_activeTab == 'Episodes') _fetchEpisodes();
    } catch (e) {
      await _openingReady.future;
      if (!isCurrent()) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  void _syncDetailTabs() {
    if (_detailTabController.length == _tabs.length) return;
    final selected = _tabs
        .indexOf(_activeTab)
        .clamp(0, _tabs.length - 1)
        .toInt();
    final oldController = _detailTabController;
    oldController.removeListener(_onTabChanged);
    _detailTabController = ThadamTabController(
      length: _tabs.length,
      vsync: this,
      initialIndex: selected,
    );
    _detailTabController.addListener(_onTabChanged);
    oldController.dispose();
  }

  void _onTabChanged() {
    if (_detailTabController.indexIsChanging ||
        _detailTabController.index != _tabs.indexOf(_activeTab)) {
      final tab = _tabs[_detailTabController.index];
      if (_activeTab != tab && mounted) {
        setState(() => _activeTab = tab);
        if (tab == 'Episodes') _fetchEpisodes();
        if (tab == 'Activity') _loadActivity();
      }
    }
  }

  int? _malIdFrom(Map<String, dynamic>? media) {
    final rawId = media?['idMal'];
    final malId = switch (rawId) {
      int value => value,
      num value => value.toInt(),
      String value => int.tryParse(value),
      _ => null,
    };
    return malId != null && malId > 0 ? malId : null;
  }

  Future<void> _fetchEpisodes() async {
    final m = _episodeSource;
    if (m == null || identical(m, _requestedEpisodeSource)) return;
    _requestedEpisodeSource = m;

    setState(() {
      _episodesLoading = true;
      _episodesError = null;
    });

    final titles = _titleCandidates(m['title'] as Map<String, dynamic>?);
    final malId = _malIdFrom(m);
    final streaming = (m['streamingEpisodes'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final schedule = (m['airingSchedule']?['nodes'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final totalEpisodes = m['episodes'] as int?;

    try {
      final result = await _episodeService.fetchEpisodes(
        mediaId: widget.mediaId,
        malId: malId,
        titles: titles,
        format: m['format'] as String?,
        totalEpisodes: totalEpisodes,
        streamingEpisodes: streaming,
        airingSchedule: schedule,
      );

      if (mounted && identical(_episodeSource, m)) {
        setState(() {
          _episodeData = result.episodes;
          _episodeProvider = result.provider;
          _episodesLoading = false;
        });
      }
    } catch (error) {
      if (mounted && identical(_episodeSource, m)) {
        setState(() {
          _episodesError = error.toString();
          _episodesLoading = false;
        });
      }
    }
  }

  List<String> _titleCandidates(Map<String, dynamic>? titles) => [
    titles?['english'] as String? ?? '',
    titles?['romaji'] as String? ?? '',
    titles?['native'] as String? ?? '',
  ];

  void _openEditListEntry() {
    final viewerId = _client.viewerId;
    if (viewerId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        ThadamSnackBar(
          content: Text('Please connect your AniList account first'),
        ),
      );
      return;
    }

    showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: context.thadamAnimationStyle,
      isScrollControlled: true,
      enableDrag: false,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .94,
      ),
      backgroundColor: Colors.transparent,
      useSafeArea: true,
      builder: (ctx) => ListEntryEditor(
        mediaId: widget.mediaId,
        existingEntry: _listEntry,
        isAdult: _isAdultMedia,
        title: _media == null
            ? (widget.initialItem?.title ?? 'Details')
            : _titleFrom(_media?['title'] as Map<String, dynamic>?),
        coverUrl:
            (_media?['coverImage']?['large'] as String?) ??
            widget.initialItem?.coverImage ??
            '',
        releaseDate: _media?['startDate'] as Map<String, dynamic>?,
        maxVolumes: _media?['volumes'] as int?,
        episodeDuration: _media?['duration'] as int?,
        maxEpisodes: _media?['episodes'] as int?,
        maxChapters: _media?['chapters'] as int?,
        isAnime: (_media?['type'] ?? widget.initialItem?.type) == 'ANIME',
        onSaved: (newEntry) {
          if (!mounted || viewerId != _client.viewerId) return;
          setState(() {
            _listEntry = newEntry;
            _entryViewerId = viewerId;
            _invalidateActivity();
          });
          if (_activeTab == 'Activity') _loadActivity();
          if (newEntry?['status'] == 'COMPLETED') {
            showThadamConfetti(context);
          }
        },
      ),
    );
  }

  Future<void> _toggleFavourite() async {
    final m = _media;
    if (m == null) return;
    if (!getIt<AuthService>().isLoggedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        ThadamSnackBar(
          content: Text('Please connect your AniList account first'),
        ),
      );
      return;
    }

    final isAnime = (m['type'] ?? widget.initialItem?.type) != 'MANGA';
    final mutation = isAnime
        ? r'''
    mutation ToggleAnimeFavourite($animeId: Int) {
      ToggleFavourite(animeId: $animeId) {
        anime { nodes { id } }
      }
    }
    '''
        : r'''
    mutation ToggleMangaFavourite($mangaId: Int) {
      ToggleFavourite(mangaId: $mangaId) {
        manga { nodes { id } }
      }
    }
    ''';

    try {
      final variables = isAnime
          ? {'animeId': widget.mediaId}
          : {'mangaId': widget.mediaId};
      await _client.query(mutation, variables: variables);
      if (mounted) {
        setState(
          () => _media = {...m, 'isFavourite': !(m['isFavourite'] == true)},
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(ThadamSnackBar(content: Text('Favourite failed: $e')));
      }
    }
  }

  void _copyTitle(String title) {
    Clipboard.setData(ClipboardData(text: title));
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(ThadamSnackBar(content: Text('Title copied')));
  }

  bool? get _isAdultMedia =>
      (_media?['isAdult'] as bool?) ?? widget.initialItem?.isAdult;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: SettingsManager(),
    builder: (context, _) => _buildDetails(context),
  );

  Widget _buildDetails(BuildContext context) {
    final colors = context.thadamColors;
    final settings = SettingsManager();
    final m = _media;
    if (!settings.allowsMedia(_isAdultMedia) &&
        (_isAdultMedia == true || m != null)) {
      return Scaffold(
        appBar: AppBar(title: const Text('Details')),
        body: const Center(
          child: Text('This title is hidden by your content settings.'),
        ),
      );
    }
    final initial = settings.allowsMedia(_isAdultMedia)
        ? widget.initialItem
        : null;
    final title = m != null
        ? _titleFrom(m['title'] as Map<String, dynamic>?)
        : (initial?.title ?? 'Details');
    final bannerUrl = m?['bannerImage'] ?? initial?.bannerImage;
    final coverUrl =
        m?['coverImage']?['extraLarge'] ??
        m?['coverImage']?['large'] ??
        initial?.coverImage ??
        '';
    final rating = m == null ? initial?.averageScore : m['averageScore'];
    final status = m == null ? initial?.status : m['status'];
    final bookmarkItem = MediaItem(
      id: widget.mediaId,
      title: title,
      coverImage: coverUrl as String,
      type: (m?['type'] as String?) ?? initial?.type,
      format: (m?['format'] as String?) ?? initial?.format,
      isAdult: _isAdultMedia,
    );
    final summary = [
      if (_displayEnum(m == null ? initial?.format : m['format'])
          case final format?)
        format,
      if ((m == null ? initial?.episodes : m['episodes']) case final int n)
        '$n eps',
      if ((m == null ? initial?.chapters : m['chapters']) case final int n)
        '$n ch',
      if (m?['season'] != null && m?['seasonYear'] != null)
        '${_displayEnum(m?['season'])} ${m?['seasonYear']}',
    ].join(' · ');

    return Scaffold(
      backgroundColor: colors.background,
      bottomNavigationBar: Material(
        color: colors.surface,
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(46),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            ),
            onPressed: _media == null ? null : _openEditListEntry,
            icon: Icon(switch (_listEntry?['status']) {
              'COMPLETED' => LucideIcons.circle_check,
              null when _listEntry == null => LucideIcons.bookmark_plus,
              _ => LucideIcons.pencil,
            }, size: 17),
            label: Text(
              _listEntry == null
                  ? 'Add to list'
                  : '${listEntryStatusLabel(_listEntry!['status'] as String? ?? '', _isAnime)}'
                        '  /  ${_isAnime ? 'EP' : 'CH'} ${_listEntry!['progress'] ?? 0}',
            ),
          ),
        ),
      ),
      body: ThadamRefreshIndicator(
        onRefresh: () => _activeTab == 'Activity'
            ? _loadActivity(refresh: true)
            : _fetchDetails(),
        child: NestedScrollView(
          headerSliverBuilder:
              (BuildContext context, bool innerBoxIsScrolled) => <Widget>[
                // Dynamic SliverAppBar with Banner and Floating Cover
                SliverAppBar(
                  expandedHeight: 180,
                  pinned: true,
                  backgroundColor: colors.background,
                  elevation: 0,
                  title: Builder(
                    builder: (context) {
                      final extent = context
                          .dependOnInheritedWidgetOfExactType<
                            FlexibleSpaceBarSettings
                          >();
                      if (extent != null &&
                          extent.currentExtent > extent.minExtent + 8) {
                        return const SizedBox.shrink();
                      }
                      return Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.display(
                          color: colors.text,
                          fontSize: 16,
                        ),
                      );
                    },
                  ),
                  leading: IconButton(
                    tooltip: 'Back',
                    icon: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.5),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        LucideIcons.arrow_left,
                        color: Colors.white,
                        size: 17,
                      ),
                    ),
                    onPressed: () => Navigator.pop(context),
                  ),
                  actions: [
                    if (Bookmark.supports(bookmarkItem))
                      BookmarkButton(
                        key: ValueKey((bookmarkItem.type, bookmarkItem.id)),
                        item: bookmarkItem,
                      ),
                    if (m?['siteUrl'] != null)
                      IconButton(
                        tooltip: 'Share title',
                        icon: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.5),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            LucideIcons.share_2,
                            color: Colors.white,
                            size: 17,
                          ),
                        ),
                        onPressed: () => SharePlus.instance.share(
                          ShareParams(text: m!['siteUrl'] as String),
                        ),
                      ),
                    IconButton(
                      tooltip: m?['isFavourite'] == true
                          ? 'Remove from favorites'
                          : 'Add to favorites',
                      icon: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.5),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          (m?['isFavourite'] == true)
                              ? LucideIcons.heart
                              : LucideIcons.heart_plus,
                          color: (m?['isFavourite'] == true)
                              ? Colors.redAccent
                              : Colors.white,
                          size: 17,
                        ),
                      ),
                      onPressed: _toggleFavourite,
                    ),
                    if (m?['siteUrl'] != null)
                      IconButton(
                        icon: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.5),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            LucideIcons.external_link,
                            color: Colors.white,
                            size: 17,
                          ),
                        ),
                        onPressed: () =>
                            launchUrl(Uri.parse(m!['siteUrl'] as String)),
                      ),
                  ],
                  flexibleSpace: detailBanner(
                    colors,
                    coverUrl,
                    adult: _isAdultMedia,
                    bannerUrl: bannerUrl as String?,
                  ),
                ),

                // Header Section: Cover + Title + Metadata
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        detailCover(
                          colors,
                          coverUrl,
                          adult: _isAdultMedia,
                          anime: _isAnime,
                          tag: widget.coverHeroTag,
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              GestureDetector(
                                onTap: () => _copyTitle(title),
                                onLongPress: () => _copyTitle(title),
                                child: Text(
                                  title,
                                  style: AppTypography.display(
                                    color: colors.text,
                                    fontSize: 21,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              if (m != null &&
                                  m['title']?['native'] != null &&
                                  m['title']?['native'] != title)
                                Text(
                                  m['title']['native'] as String,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.sans(
                                    color: colors.textMuted,
                                    fontSize: 13,
                                  ),
                                ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  if (rating case final num score)
                                    detailBadge(
                                      colors,
                                      (score / 10).toStringAsFixed(1),
                                      colors.star,
                                      LucideIcons.star,
                                    ),
                                  if (status case final String mediaStatus)
                                    detailBadge(
                                      colors,
                                      _displayEnum(mediaStatus)!,
                                      switch (mediaStatus) {
                                        'RELEASING' => colors.success,
                                        'NOT_YET_RELEASED' => colors.info,
                                        'CANCELLED' => colors.error,
                                        _ => colors.textMuted,
                                      },
                                      mediaStatus == 'FINISHED'
                                          ? LucideIcons.circle_check
                                          : LucideIcons.circle,
                                    ),
                                ],
                              ),
                              if (summary.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: Text(
                                    summary,
                                    style: AppTypography.sans(
                                      color: colors.textMuted,
                                      fontSize: 13,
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

                // Pinned Segmented Control Tabs
                SliverOverlapAbsorber(
                  handle: NestedScrollView.sliverOverlapAbsorberHandleFor(
                    context,
                  ),
                  sliver: SliverPersistentHeader(
                    pinned: true,
                    delegate: detailTabs(
                      colors,
                      _tabs,
                      controller: _detailTabController,
                    ),
                  ),
                ),
              ],
          body: TabBarView(
            controller: _detailTabController,
            children: _tabs.map((tab) {
              return Builder(
                builder: (BuildContext tabContext) {
                  return CustomScrollView(
                    key: ValueKey('detail-${widget.mediaId}-$tab'),
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      SliverOverlapInjector(
                        handle: NestedScrollView.sliverOverlapAbsorberHandleFor(
                          tabContext,
                        ),
                      ),
                      ..._tabSlivers(tab, colors),
                    ],
                  );
                },
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  List<Widget> _tabSlivers(String tab, ThadamColors colors) {
    if (tab == 'Activity') {
      return [
        ..._buildActivityTab(colors),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ];
    }
    if (_media == null) {
      return [
        if (tab == 'Details')
          if (_listEntry case final entry?)
            SliverToBoxAdapter(child: _progressCards(colors, entry)),
        if (_loading)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: ThadamSpinner()),
            ),
          ),
        if (_error != null)
          SliverToBoxAdapter(
            child: Column(
              children: [
                Icon(
                  LucideIcons.circle_exclamation_point,
                  size: 41,
                  color: colors.error,
                ),
                const SizedBox(height: 12),
                Text(
                  'Error loading details',
                  style: AppTypography.sans(color: colors.text),
                ),
                TextButton(
                  onPressed: _fetchDetails,
                  child: const Text('RETRY'),
                ),
              ],
            ),
          ),
      ];
    }

    final content = switch (tab) {
      'Details' => _buildInfoTab(colors),
      'Episodes' => _buildEpisodesTab(colors),
      'Publication' => [
        if (_media case final media?)
          MangaPublicationSliver(
            key: ValueKey(media['id']),
            media: media,
            active: _activeTab == 'Publication',
          ),
      ],
      'Characters' => _buildCharactersTab(colors),
      'Related' => _buildRelationsTab(colors),
      'Stats' => _buildStatsTab(colors),
      'Reviews' => _buildReviewsTab(colors),
      _ => <Widget>[],
    };
    return [...content, const SliverToBoxAdapter(child: SizedBox(height: 24))];
  }

  Future<void> _loadActivity({
    bool refresh = false,
    bool nextPage = false,
  }) async {
    final viewerId = _client.viewerId;
    if (viewerId == null) return;
    final accountChanged = viewerId != _activityViewerId;
    if (!accountChanged &&
        (_activityLoading || (!refresh && !nextPage && _activityPage > 0))) {
      return;
    }
    final append = nextPage && !accountChanged && !refresh;
    final page = append ? _activityPage + 1 : 1;
    final request = ++_activityRequest;
    setState(() {
      if (accountChanged) {
        _activity.clear();
        _activityPage = 0;
        _activityHasNextPage = false;
        _activityViewerId = viewerId;
      }
      _activityLoading = true;
      _failedActivityAppend = null;
    });

    try {
      final data = await _client.query(
        r'''
        query MyTitleActivity($viewerId: Int!, $mediaId: Int!, $page: Int!) {
          Page(page: $page, perPage: 20) {
            pageInfo { hasNextPage }
            activities(userId: $viewerId, mediaId: $mediaId, type: MEDIA_LIST, sort: ID_DESC) {
              ... on ListActivity { id status progress createdAt }
            }
          }
        }
        ''',
        variables: {
          'viewerId': viewerId,
          'mediaId': widget.mediaId,
          'page': page,
        },
      );
      if (!mounted ||
          request != _activityRequest ||
          _client.viewerId != viewerId) {
        return;
      }

      final result = data['Page'] as Map<String, dynamic>?;
      final rows = (result?['activities'] as List? ?? const [])
          .whereType<Map<String, dynamic>>();
      setState(() {
        if (!append) _activity.clear();
        final ids = _activity.map((row) => row['id']).toSet();
        _activity.addAll(
          rows.where((row) => row['id'] is int && ids.add(row['id'])),
        );
        _activityPage = page;
        _activityHasNextPage = result?['pageInfo']?['hasNextPage'] == true;
        _activityLoading = false;
      });
    } catch (_) {
      if (!mounted ||
          request != _activityRequest ||
          _client.viewerId != viewerId) {
        return;
      }
      setState(() {
        _activityLoading = false;
        _failedActivityAppend = append;
      });
    }
  }

  List<Widget> _buildActivityTab(ThadamColors colors) {
    const icon = LucideIcons.activity;
    final viewerId = _client.viewerId;
    if (viewerId == null) {
      return [
        _emptySliver(colors, icon, 'Connect AniList to see your activity'),
      ];
    }
    if (_activityViewerId != viewerId ||
        (_activityLoading && _activity.isEmpty)) {
      return const [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(child: ThadamSpinner()),
        ),
      ];
    }
    if (_activity.isEmpty && _failedActivityAppend == null) {
      return [_emptySliver(colors, icon, 'No activity for this title yet')];
    }

    final localizations = MaterialLocalizations.of(context);
    return [
      SliverList.builder(
        itemCount: _activity.length,
        itemBuilder: (context, index) {
          final row = _activity[index];
          final status = (row['status'] as String?)?.trim() ?? '';
          final progress = (row['progress'] as String?)?.trim() ?? '';
          final label = status.isEmpty
              ? 'List update'
              : status[0].toUpperCase() + status.substring(1);
          final timestamp = row['createdAt'] as int?;
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 3, 16, 3),
            child: Card(
              margin: EdgeInsets.zero,
              color: colors.surface,
              child: ListTile(
                leading: Icon(
                  status.toLowerCase() == 'completed'
                      ? LucideIcons.circle_check
                      : icon,
                  size: 18,
                  color: colors.accent,
                ),
                title: Text(progress.isEmpty ? label : '$label $progress'),
                subtitle: timestamp == null
                    ? null
                    : Text(
                        localizations.formatMediumDate(
                          DateTime.fromMillisecondsSinceEpoch(timestamp * 1000),
                        ),
                      ),
              ),
            ),
          );
        },
      ),
      if (_activityLoading ||
          _failedActivityAppend != null ||
          _activityHasNextPage)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Center(
              child: _activityLoading
                  ? const ThadamSpinner()
                  : TextButton(
                      onPressed: () => _loadActivity(
                        refresh: _failedActivityAppend == false,
                        nextPage: _failedActivityAppend ?? _activityHasNextPage,
                      ),
                      child: Text(
                        _failedActivityAppend != null
                            ? 'Retry loading activity'
                            : 'Load older activity',
                      ),
                    ),
            ),
          ),
        ),
    ];
  }

  String _titleFrom(Map<String, dynamic>? titles) {
    final t = titles ?? {};
    final romaji = t['romaji'] as String?;
    final english = t['english'] as String?;
    final native = t['native'] as String?;
    return switch (SettingsManager().defaultTitleLanguage) {
      TitleLanguage.english => english ?? romaji ?? native ?? 'Details',
      TitleLanguage.native => native ?? romaji ?? english ?? 'Details',
      TitleLanguage.romaji => romaji ?? english ?? native ?? 'Details',
    };
  }

  List<Widget> _buildInfoTab(ThadamColors colors) {
    final m = _media ?? {};
    final rawDesc =
        (m['description'] as String?)?.replaceAll(RegExp(r'<[^>]*>'), '') ??
        'No description available.';
    final genres = (m['genres'] as List?)?.whereType<String>().toList() ?? [];
    void openGenre(String genre) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => BrowseScreen(
            initialFilter: BrowseFilter(
              type: _isAnime ? 'ANIME' : 'MANGA',
              genres: [genre],
            ),
          ),
        ),
      );
    }

    final ranks = {
      for (final tag
          in (m['tags'] as List? ?? []).whereType<Map<String, dynamic>>())
        if (tag['isMediaSpoiler'] != true &&
            tag['name'] is String &&
            tag['name'] != '')
          (tag['name'] as String): tag['rank'] as int?,
    };

    final entryDates = _entryViewerId == _client.viewerId ? _listEntry : null;
    final started = _formatDate(
      entryDates?['startedAt'] as Map<String, dynamic>?,
    );
    final completed = entryDates?['status'] == 'COMPLETED'
        ? _formatDate(entryDates?['completedAt'] as Map<String, dynamic>?)
        : null;

    return [
      if ((_isAnime ? _upcomingEpisode : null) case final upcoming?)
        SliverToBoxAdapter(child: _upcomingEpisodeCard(colors, upcoming)),
      if (genres.isNotEmpty)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: colors.minimal
                ? detailGenres(colors, [
                    for (final genre in genres) (genre, () => openGenre(genre)),
                  ])
                : Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final genre in genres)
                        ThadamOutlineChip(
                          label: genre,
                          onTap: () => openGenre(genre),
                        ),
                    ],
                  ),
          ),
        ),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Synopsis',
                style: AppTypography.display(color: colors.text, fontSize: 18),
              ),
              const SizedBox(height: 8),
              LayoutBuilder(
                builder: (context, constraints) {
                  final style = AppTypography.sans(
                    color: colors.text,
                    fontSize: 15,
                    height: 1.55,
                  );
                  final painter = TextPainter(
                    text: TextSpan(text: rawDesc, style: style),
                    textDirection: Directionality.of(context),
                    textScaler: MediaQuery.textScalerOf(context),
                    maxLines: 3,
                  )..layout(maxWidth: constraints.maxWidth);
                  final hasMore = painter.didExceedMaxLines;
                  painter.dispose();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        rawDesc,
                        style: style,
                        maxLines: _isDescriptionExpanded ? null : 3,
                        overflow: _isDescriptionExpanded
                            ? null
                            : TextOverflow.ellipsis,
                      ),
                      if (hasMore)
                        TextButton.icon(
                          onPressed: () => setState(
                            () => _isDescriptionExpanded =
                                !_isDescriptionExpanded,
                          ),
                          icon: Icon(
                            _isDescriptionExpanded
                                ? LucideIcons.chevron_up
                                : LucideIcons.chevron_down,
                            size: 16,
                          ),
                          label: Text(
                            _isDescriptionExpanded ? 'Show less' : 'Read more',
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
          child: Card(
            margin: EdgeInsets.zero,
            color: colors.minimal ? Colors.transparent : colors.surface,
            elevation: colors.minimal ? 0 : null,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: colors.minimal
                  ? BorderSide.none
                  : BorderSide(color: colors.border),
            ),
            child: ListTile(
              leading: Icon(LucideIcons.message_square, color: colors.accent),
              title: const Text('Community reviews'),
              trailing: const Icon(LucideIcons.chevron_right, size: 18),
              onTap: () =>
                  _detailTabController.animateTo(_tabs.indexOf('Reviews')),
            ),
          ),
        ),
      ),
      if (started != null || completed != null)
        SliverToBoxAdapter(child: _trackingDates(colors, started, completed)),
      if (_listEntry case final entry?)
        SliverToBoxAdapter(child: _progressCards(colors, entry)),
      SliverToBoxAdapter(
        child: detailInfoCards(colors, 'Series information', [
          ('Format', _displayEnum(m['format']) ?? 'Unknown'),
          ('Status', _displayEnum(m['status']) ?? 'Unknown'),
          if (m['source'] != null) ('Source', _displayEnum(m['source'])!),
          if (m['countryOfOrigin'] != null)
            ('Origin', '${m['countryOfOrigin']}'),
          if (m['episodes'] != null) ('Episodes', '${m['episodes']}'),
          if (m['chapters'] != null) ('Chapters', '${m['chapters']}'),
          if (m['volumes'] != null) ('Volumes', '${m['volumes']}'),
          if (m['duration'] != null)
            ('Episode duration', '${m['duration']} min'),
          if (m['season'] != null && m['seasonYear'] != null)
            ('Season', '${_displayEnum(m['season'])} ${m['seasonYear']}'),
          if (_formatDate(m['startDate'] as Map<String, dynamic>?)
              case final started?)
            (_isAnime ? 'First aired' : 'First published', started),
          if (_formatDate(m['endDate'] as Map<String, dynamic>?)
              case final ended?)
            ('Finished', ended),
        ]),
      ),
      if ((m['studios']?['nodes'] as List?)?.isNotEmpty ?? false)
        SliverToBoxAdapter(
          child: _detailDataSection(
            colors,
            'Studios',
            (m['studios']['nodes'] as List)
                .whereType<Map<String, dynamic>>()
                .map((studio) => studio['name'] as String? ?? '')
                .where((name) => name.isNotEmpty)
                .toList(),
          ),
        ),
      if ((m['staff']?['nodes'] as List?)?.isNotEmpty ?? false)
        SliverToBoxAdapter(
          child: _detailDataSection(
            colors,
            'Staff',
            (m['staff']['nodes'] as List)
                .whereType<Map<String, dynamic>>()
                .map((person) => person['name']?['full'] as String? ?? '')
                .where((name) => name.isNotEmpty)
                .toList(),
          ),
        ),
      if (ranks.isNotEmpty)
        SliverToBoxAdapter(
          child: _detailDataSection(
            colors,
            'Tags',
            ranks.keys.take(12).toList(),
            labelFor: (name) =>
                ranks[name] == null ? name : '$name (${ranks[name]}%)',
          ),
        ),
      if ((m['synonyms'] as List?)?.isNotEmpty ?? false)
        SliverToBoxAdapter(
          child: _detailDataSection(
            colors,
            'Alternative titles',
            (m['synonyms'] as List)
                .whereType<String>()
                .where((title) => title.isNotEmpty)
                .take(6)
                .toList(),
          ),
        ),
      if ((m['externalLinks'] as List?)?.isNotEmpty ?? false)
        SliverToBoxAdapter(
          child: _externalLinksSection(colors, m['externalLinks'] as List),
        ),
    ];
  }

  Widget _trackingDates(
    ThadamColors colors,
    String? started,
    String? completed,
  ) {
    Widget date(IconData icon, String label, String value) => Wrap(
      spacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Icon(icon, size: 14, color: colors.accent),
        Text(
          label,
          style: AppTypography.sans(color: colors.textMuted, fontSize: 12),
        ),
        Text(
          value,
          style: AppTypography.sans(
            color: colors.text,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.border),
      ),
      child: Wrap(
        spacing: 16,
        runSpacing: 8,
        children: [
          if (started != null) date(LucideIcons.calendar, 'Started', started),
          if (completed != null)
            date(LucideIcons.circle_check, 'Completed', completed),
        ],
      ),
    );
  }

  String? _formatDate(Map<String, dynamic>? date) {
    final year = date?['year'] as int?;
    if (year == null) return null;
    final month = date?['month'] as int?;
    final day = date?['day'] as int?;
    if (month == null) return '$year';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final monthLabel = month >= 1 && month <= 12 ? months[month - 1] : '$month';
    return day == null ? '$monthLabel $year' : '$monthLabel $day, $year';
  }

  Widget _detailDataSection(
    ThadamColors colors,
    String title,
    List<String> values, {
    String Function(String)? labelFor,
  }) {
    if (values.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: AppTypography.display(color: colors.text, fontSize: 15),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: values
                .map(
                  (value) => ThadamOutlineChip(
                    compact: true,
                    onTap: title == 'Alternative titles'
                        ? null
                        : () => _openDetailValue(title, value),
                    label: labelFor?.call(value) ?? value,
                  ),
                )
                .toList(),
          ),
        ],
      ),
    );
  }

  void _openDetailValue(String section, String value) {
    if (section == 'Tags') {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => BrowseScreen(
            initialFilter: BrowseFilter(
              type: _isAnime ? 'ANIME' : 'MANGA',
              tags: [value],
              isAdult: SettingsManager().showAdultContent,
            ),
          ),
        ),
      );
      return;
    }
    final key = section == 'Studios'
        ? 'studios'
        : section == 'Staff'
        ? 'staff'
        : null;
    if (key == null) return;
    final nodes = (_media?[key]?['nodes'] as List? ?? [])
        .whereType<Map<String, dynamic>>();
    for (final node in nodes) {
      final name = key == 'studios' ? node['name'] : node['name']?['full'];
      if (name == value && node['id'] is int) {
        EntityDetails.open(
          context,
          node['id'] as int,
          key == 'studios' ? 'Studio' : 'Staff',
          onOpenWork: _openKnownWork,
        );
      }
    }
  }

  String _progressLabel(Object? progress, Object? total) =>
      total == null ? '${progress ?? 0}' : '${progress ?? 0} / $total';

  String _watchTime(int minutes) =>
      minutes < 60 ? '${minutes}m' : '${minutes ~/ 60}h ${minutes % 60}m';

  String? _displayEnum(Object? value) {
    if (value == null) return null;
    final text = value.toString().replaceAll('_', ' ');
    if (text.length <= 3) return text;
    return text[0] + text.substring(1).toLowerCase();
  }

  List<Widget> _buildEpisodesTab(ThadamColors colors) {
    final watched = _listEntry?['progress'] as int? ?? 0;
    if (_episodesLoading) {
      return const [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(child: ThadamSpinner()),
        ),
      ];
    }

    if (_episodeData.isEmpty) {
      return [
        _emptySliver(
          colors,
          LucideIcons.list_video,
          _episodesError ?? 'No episode data available',
        ),
      ];
    }

    return episodeSlivers(colors, _episodeData, watched);
  }

  Widget _externalLinksSection(ThadamColors colors, List<dynamic> links) {
    final usableLinks = links
        .whereType<Map<String, dynamic>>()
        .where((link) => (link['url'] as String?)?.isNotEmpty ?? false)
        .toList();
    final groups = {
      if (_isAnime)
        'Watch online': usableLinks.where(
          (link) => link['type'] == 'STREAMING',
        ),
      'External links': usableLinks.where(
        (link) => !_isAnime || link['type'] != 'STREAMING',
      ),
    };

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final group in groups.entries)
            if (group.value.isNotEmpty) ...[
              Text(
                group.key,
                style: AppTypography.display(color: colors.text, fontSize: 15),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final link in group.value)
                    ThadamOutlineChip(
                      compact: true,
                      icon: link['type'] == 'STREAMING'
                          ? LucideIcons.play
                          : LucideIcons.external_link,
                      label: link['site'] as String? ?? 'Link',
                      onTap: () => launchUrl(
                        Uri.parse(link['url'] as String),
                        mode: LaunchMode.externalApplication,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
            ],
        ],
      ),
    );
  }

  String? get _seriesPoster =>
      _media?['coverImage']?['large'] as String? ??
      _media?['coverImage']?['extraLarge'] as String? ??
      widget.initialItem?.coverImage;

  @override
  String? get episodePoster => _seriesPoster;
  @override
  bool? get adultEpisodes => _isAdultMedia;
  @override
  String? get episodeSource => _episodeProvider;

  Widget _upcomingEpisodeCard(
    ThadamColors colors,
    UpcomingAnimeEpisode upcoming,
  ) {
    final now = DateTime.now();
    final diff = upcoming.airingAt.difference(now);
    final localizations = MaterialLocalizations.of(context);
    final airingAt = upcoming.airingAt.toLocal();
    final date = localizations.formatMediumDate(airingAt);
    final time = localizations.formatTimeOfDay(
      TimeOfDay.fromDateTime(airingAt),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    String countdown;
    if (diff.inDays > 0) {
      countdown = '${diff.inDays}d ${diff.inHours % 24}h';
    } else if (diff.inHours > 0) {
      countdown = '${diff.inHours}h ${diff.inMinutes % 60}m';
    } else if (diff.inMinutes > 0) {
      countdown = '${diff.inMinutes}m';
    } else {
      countdown = 'Airing now';
    }
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.accent.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(AppConstants.cardRadius),
      ),
      child: Row(
        children: [
          Icon(LucideIcons.clock, color: colors.onAccent, size: 24),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Next episode / EP ${upcoming.episodeNumber}',
                  style: AppTypography.sans(
                    color: colors.onAccent,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  countdown,
                  style: AppTypography.display(
                    color: colors.onAccent,
                    fontSize: 22,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '$date, $time',
                  style: AppTypography.sans(
                    color: colors.onAccent,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildStatsTab(ThadamColors colors) {
    final stats = _media?['stats'] as Map<String, dynamic>?;
    if (stats == null) {
      return [
        _emptySliver(
          colors,
          LucideIcons.chart_no_axes_column,
          'No stats available',
        ),
      ];
    }
    final scores =
        (stats['scoreDistribution'] as List?)
            ?.whereType<Map<String, dynamic>>()
            .toList() ??
        [];
    final statuses =
        (stats['statusDistribution'] as List?)
            ?.whereType<Map<String, dynamic>>()
            .toList() ??
        [];
    final localizations = MaterialLocalizations.of(context);
    final score = _media?['averageScore'] as int?;
    final popularity = _media?['popularity'] as int?;
    final favorites = _media?['favourites'] as int?;
    final cards = [
      if (score != null)
        statCard(
          colors,
          LucideIcons.star,
          '$score%',
          'Average score',
          iconColor: colors.star,
        ),
      if (popularity != null)
        statCard(
          colors,
          LucideIcons.trending_up,
          localizations.formatDecimal(popularity),
          'Popularity',
        ),
      if (favorites != null)
        statCard(
          colors,
          LucideIcons.heart,
          localizations.formatDecimal(favorites),
          'Favorites',
          iconColor: colors.error,
        ),
    ];

    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: statCards(cards),
        ),
      ),
      if (scores.isNotEmpty)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: scoreDistribution(colors, [
              for (final e in scores)
                (
                  score: e['score'] as int? ?? 0,
                  amount: e['amount'] as int? ?? 0,
                ),
            ], scale: 100),
          ),
        ),
      if (statuses.isNotEmpty)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: statDistribution(context, [
              for (final e in statuses)
                (
                  label: listEntryStatusLabel(
                    e['status'] as String? ?? 'Unknown',
                    _isAnime,
                  ),
                  count: e['amount'] as int? ?? 0,
                  color: colors.forStatus(e['status']?.toString() ?? ''),
                ),
            ]),
          ),
        ),
    ];
  }

  List<Widget> _buildReviewsTab(ThadamColors colors) {
    final reviews =
        (_media?['reviews']?['nodes'] as List?)
            ?.whereType<Map<String, dynamic>>()
            .toList() ??
        [];
    if (reviews.isEmpty)
      return [
        _emptySliver(
          colors,
          LucideIcons.messages_square,
          'No reviews available',
        ),
      ];
    return [
      SliverList.builder(
        itemCount: reviews.length,
        itemBuilder: (context, index) {
          final review = reviews[index];
          final user = review['user'] as Map<String, dynamic>? ?? {};
          return Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => _showReview(review),
              borderRadius: BorderRadius.circular(AppConstants.cardRadius),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                padding: const EdgeInsets.all(14),
                decoration: colors.minimal
                    ? BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: colors.border, width: .5),
                        ),
                      )
                    : BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(
                          AppConstants.cardRadius,
                        ),
                        border: Border.all(color: colors.border),
                      ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          LucideIcons.message_square,
                          color: colors.accent,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            user['name'] as String? ?? 'AniList user',
                            style: AppTypography.sans(
                              color: colors.text,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          '${review['rating'] ?? 0}/${review['ratingAmount'] ?? 0}',
                          style: AppTypography.monoLabel(
                            color: colors.textMuted,
                            fontSize: 10,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          LucideIcons.chevron_right,
                          color: colors.textMuted,
                          size: 16,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      review['summary'] as String? ?? 'No summary',
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.sans(
                        color: colors.text,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    ];
  }

  void _showReview(Map<String, dynamic> review) {
    final colors = context.thadamColors;
    final user = review['user'] as Map<String, dynamic>? ?? {};
    final body =
        review['body'] as String? ??
        review['summary'] as String? ??
        'No review text provided.';
    showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: context.thadamAnimationStyle,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: .72,
        minChildSize: .45,
        maxChildSize: .94,
        builder: (context, controller) => Container(
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: ListView(
            controller: controller,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.border,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                user['name'] as String? ?? 'AniList user',
                style: AppTypography.display(color: colors.text, fontSize: 20),
              ),
              const SizedBox(height: 4),
              Text(
                '${review['rating'] ?? 0} helpful votes',
                style: AppTypography.sans(
                  color: colors.textMuted,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                body,
                style: AppTypography.sans(
                  color: colors.text,
                  fontSize: 15,
                  height: 1.55,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  SliverToBoxAdapter _emptySliver(
    ThadamColors colors,
    IconData icon,
    String text,
  ) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Center(
          child: Column(
            children: [
              Icon(icon, color: colors.textMuted, size: 36),
              const SizedBox(height: 12),
              Text(text, style: AppTypography.sans(color: colors.textMuted)),
            ],
          ),
        ),
      ),
    );
  }

  void _openKnownWork(BuildContext context, MediaItem work) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MediaDetailScreen(mediaId: work.id, initialItem: work),
      ),
    );
  }

  void _openCharacter(Map<String, dynamic> character) {
    final characterId = character['id'] as int?;
    if (characterId != null) {
      EntityDetails.open(
        context,
        characterId,
        'Character',
        fullPage: true,
        onOpenWork: _openKnownWork,
      );
    }
  }

  List<Widget> _buildCharactersTab(ThadamColors colors) {
    final edges = (_media?['characters']?['edges'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final people = <int, (Map<String, dynamic>, String)>{};
    for (final edge in edges) {
      for (final actor
          in (edge['voiceActors'] as List? ?? [])
              .whereType<Map<String, dynamic>>()) {
        if (actor['id'] case final int id) {
          people[id] = (actor, 'Voice actor');
        }
      }
    }
    for (final staff
        in (_media?['staff']?['nodes'] as List? ?? [])
            .whereType<Map<String, dynamic>>()) {
      if (staff['id'] case final int id) {
        final occupation = (staff['primaryOccupations'] as List?)
            ?.whereType<String>()
            .firstOrNull;
        people.putIfAbsent(id, () => (staff, occupation ?? 'Staff'));
      }
    }
    final credits = people.entries.toList();

    if (edges.isEmpty && credits.isEmpty) {
      return [
        _emptySliver(
          colors,
          LucideIcons.users,
          'No characters or staff listed',
        ),
      ];
    }

    return [
      detailViewModeHeader(
        colors,
        'Characters',
        _charactersAsGrid,
        (value) => setState(() => _charactersAsGrid = value),
      ),
      if (edges.isEmpty)
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Text('No characters listed'),
          ),
        )
      else
        _peopleSliver(edges.length, (context, index) {
          final edge = edges[index];
          final character = edge['node'] as Map<String, dynamic>? ?? {};
          return _personCard(
            character,
            colors,
            subtitle: _displayEnum(edge['role']) ?? 'Character',
            onTap: () => _openCharacter(character),
          );
        }),
      if (credits.isNotEmpty) ...[
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
            child: Text(
              people.values.any((person) => person.$2 == 'Voice actor')
                  ? 'Voice actors & staff'
                  : 'Staff',
              style: AppTypography.display(color: colors.text, fontSize: 16),
            ),
          ),
        ),
        _peopleSliver(credits.length, (context, index) {
          final credit = credits[index];
          return _personCard(
            credit.value.$1,
            colors,
            subtitle: credit.value.$2,
            onTap: () => EntityDetails.open(
              context,
              credit.key,
              'Staff',
              fullPage: true,
              onOpenWork: _openKnownWork,
            ),
          );
        }),
      ],
    ];
  }

  Widget _peopleSliver(int count, IndexedWidgetBuilder builder) {
    if (!_charactersAsGrid) {
      return SliverList.builder(itemCount: count, itemBuilder: builder);
    }
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      sliver: SliverGrid.builder(
        itemCount: count,
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 170,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: .7,
        ),
        itemBuilder: builder,
      ),
    );
  }

  List<Widget> _buildRelationsTab(ThadamColors colors) {
    final settings = SettingsManager();
    final edges = ((_media?['relations']?['edges'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .where(
          (edge) => settings.allowsMedia(edge['node']?['isAdult'] as bool?),
        )
        .toList();
    if (edges.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Center(
              child: Text(
                'No relations listed',
                style: AppTypography.sans(color: colors.textMuted),
              ),
            ),
          ),
        ),
      ];
    }

    final groups = <String, List<Map<String, dynamic>>>{};
    for (final edge in edges) {
      final label = switch (edge['relationType']) {
        'SOURCE' || 'ADAPTATION' => 'Sources & adaptations',
        'PREQUEL' || 'SEQUEL' => 'Prequels & sequels',
        _ => 'Other related titles',
      };
      (groups[label] ??= []).add(edge);
    }

    return [
      detailViewModeHeader(
        colors,
        'Related',
        _relationsAsGrid,
        (value) => setState(() => _relationsAsGrid = value),
      ),
      for (final label in [
        'Sources & adaptations',
        'Prequels & sequels',
        'Other related titles',
      ])
        if (groups[label] case final relations?) ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text(
                label,
                style: AppTypography.display(color: colors.text, fontSize: 17),
              ),
            ),
          ),
          if (_relationsAsGrid)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              sliver: SliverGrid.builder(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 170,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 12,
                  mainAxisExtent: 228,
                ),
                itemCount: relations.length,
                itemBuilder: (context, index) =>
                    _relationCard(relations[index], colors, grid: true),
              ),
            )
          else
            SliverList.builder(
              itemCount: relations.length,
              itemBuilder: (context, index) =>
                  _relationCard(relations[index], colors),
            ),
        ],
    ];
  }

  Widget _personCard(
    Map<String, dynamic> person,
    ThadamColors colors, {
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final name = person['name']?['full'] as String? ?? subtitle;
    final image = person['image']?['medium'] as String? ?? '';
    return detailPersonCard(
      colors,
      name: name,
      image: image,
      grid: _charactersAsGrid,
      subtitle: subtitle,
      onTap: onTap,
    );
  }

  Widget _progressCards(ThadamColors colors, Map<String, dynamic> entry) {
    final m = _media;
    final initial = widget.initialItem;
    final total = m == null
        ? (_isAnime ? initial?.episodes : initial?.chapters)
        : m[_isAnime ? 'episodes' : 'chapters'];
    final duration = m?['duration'];
    final progress = entry['progress'];
    final volumes = m?['volumes'];
    return detailInfoCards(
      colors,
      _isAnime ? 'Episodes & progress' : 'Reading progress',
      [
        (
          _isAnime ? 'Episodes watched' : 'Chapters read',
          _progressLabel(progress, total),
        ),
        if (_isAnime && duration is int && progress is int)
          ('Time watched', _watchTime(duration * progress)),
        if (!_isAnime &&
            ((entry['progressVolumes'] as int? ?? 0) > 0 || volumes != null))
          ('Volumes read', _progressLabel(entry['progressVolumes'], volumes)),
      ],
    );
  }

  Widget _relationCard(
    Map<String, dynamic> edge,
    ThadamColors colors, {
    bool grid = false,
  }) {
    final node = edge['node'] as Map<String, dynamic>? ?? {};
    final relType = edge['relationType'] as String? ?? 'RELATION';
    final relId = node['id'] as int? ?? 0;
    final relTitle = _titleFrom(node['title'] as Map<String, dynamic>?);
    final relCover = node['coverImage']?['medium'] as String? ?? '';
    final isAdult = node['isAdult'] as bool?;
    final format = node['format'] as String? ?? '';
    return detailRelationCard(
      colors,
      relTitle: relTitle,
      relType: relType,
      relCover: relCover,
      isAdult: isAdult,
      format: format,
      formatLabel: _displayEnum(format),
      grid: grid,
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => MediaDetailScreen(
            mediaId: relId,
            initialItem: MediaItem(
              id: relId,
              title: relTitle,
              coverImage: relCover,
              isAdult: isAdult,
              type: node['type'] as String?,
              format: node['format'] as String?,
            ),
          ),
        ),
      ),
    );
  }
}
