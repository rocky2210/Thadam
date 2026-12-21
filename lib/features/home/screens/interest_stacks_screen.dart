import 'dart:async';

import 'package:thadam/core/constants/app_constants.dart';
import 'package:thadam/core/settings/settings_enums.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/widgets/thadam_snack_bar.dart';
import 'package:thadam/core/widgets/design/thadam_spinner.dart';
import 'package:thadam/features/detail/screens/media_detail_screen.dart';
import 'package:thadam/features/home/services/interest_stacks_service.dart';
import 'package:thadam/features/home/widgets/interest_stack_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:url_launcher/url_launcher.dart';

typedef StackTitleBuilder =
    Widget Function(InterestStack stack, InterestStackEntry entry);

class InterestStacksScreen extends StatefulWidget {
  const InterestStacksScreen({
    super.key,
    required this.service,
    required this.initialAnime,
    required this.showAdultContent,
    this.titleBuilder,
  });

  final InterestStacksService service;
  final bool initialAnime;
  final bool showAdultContent;
  final StackTitleBuilder? titleBuilder;

  @override
  State<InterestStacksScreen> createState() => _InterestStacksScreenState();
}

class _InterestStacksScreenState extends State<InterestStacksScreen> {
  late bool _anime = widget.initialAnime;
  final _items = <InterestStack>[];
  String _search = '';
  Timer? _debounce;
  int _request = 0;
  int _page = 0;
  bool _hasNext = false;
  bool _loading = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _reset();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _reset({bool debounce = false}) {
    _debounce?.cancel();
    final request = ++_request;
    setState(() {
      _items.clear();
      _page = 0;
      _hasNext = false;
      _loading = true;
      _failed = false;
    });
    if (debounce) {
      _debounce = Timer(AppConstants.debounceDelay, () => _load(request, 1));
    } else {
      _load(request, 1);
    }
  }

  Future<void> _load(int request, int page) async {
    try {
      final result = await widget.service.browse(
        anime: _anime,
        showAdultContent: widget.showAdultContent,
        search: _search,
        page: page,
      );
      if (!mounted || request != _request) return;
      setState(() {
        final previousIds = _items.map((item) => item.id).toSet();
        _items.addAll(result.items.where((item) => previousIds.add(item.id)));
        _page = page;
        _hasNext = result.hasNext;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || request != _request) return;
      setState(() {
        _failed = true;
        _loading = false;
      });
    }
  }

  void _loadNext() {
    setState(() {
      _loading = true;
      _failed = false;
    });
    _load(_request, _page + 1);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Interest stacks')),
    body: SafeArea(
      top: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  maxLength: 300,
                  textInputAction: TextInputAction.search,
                  decoration: const InputDecoration(
                    labelText: 'Search interest stacks',
                    prefixIcon: Icon(LucideIcons.search),
                    counterText: '',
                  ),
                  onChanged: (value) {
                    final search = value.trim();
                    if (search == _search) return;
                    _search = search;
                    _reset(debounce: true);
                  },
                  onSubmitted: (_) => _reset(),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final anime in [true, false])
                      ChoiceChip(
                        label: Text(anime ? 'Anime' : 'Manga'),
                        selected: _anime == anime,
                        onSelected: (selected) {
                          if (!selected) return;
                          _anime = anime;
                          _reset();
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.separated(
              key: ValueKey((_anime, _search)),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              itemCount: _items.length + 1,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                if (index == _items.length) {
                  return Center(
                    child: _loading
                        ? const Padding(
                            padding: EdgeInsets.all(16),
                            child: ThadamSpinner(),
                          )
                        : _failed || _hasNext
                        ? TextButton(
                            onPressed: _loadNext,
                            child: Text(
                              _failed
                                  ? 'Couldn’t load stacks. Retry'
                                  : 'Load more',
                            ),
                          )
                        : _items.isEmpty
                        ? const Text('No interest stacks found.')
                        : const SizedBox.shrink(),
                  );
                }
                final stack = _items[index];
                return InterestStackCard(
                  stack: stack,
                  preview: index < 4 && _search.isEmpty
                      ? StackPreview(
                          key: ValueKey(stack.id),
                          service: widget.service,
                          stack: stack,
                          showAdultContent: widget.showAdultContent,
                        )
                      : null,
                  onTap: () {
                    FocusScope.of(context).unfocus();
                    openInterestStack(
                      context,
                      widget.service,
                      stack,
                      titleBuilder: widget.titleBuilder,
                      showAdultContent: widget.showAdultContent,
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    ),
  );
}

Future<void> openInterestStack(
  BuildContext context,
  InterestStacksService service,
  InterestStack stack, {
  required bool showAdultContent,
  StackTitleBuilder? titleBuilder,
}) => Navigator.of(context).push<void>(
  MaterialPageRoute(
    builder: (_) => _InterestStackScreen(
      service: service,
      stack: stack,
      titleBuilder: titleBuilder,
      showAdultContent: showAdultContent,
    ),
  ),
);

class _InterestStackScreen extends StatefulWidget {
  const _InterestStackScreen({
    required this.service,
    required this.stack,
    required this.showAdultContent,
    this.titleBuilder,
  });

  final InterestStacksService service;
  final InterestStack stack;
  final bool showAdultContent;
  final StackTitleBuilder? titleBuilder;

  @override
  State<_InterestStackScreen> createState() => _InterestStackScreenState();
}

class _InterestStackScreenState extends State<_InterestStackScreen> {
  late Future<InterestStack> _details = _load();
  bool _grid = true;
  int? _openingId;

  Future<InterestStack> _load() => widget.service.detail(
    widget.stack.id,
    showAdultContent: widget.showAdultContent,
  );

  Future<void> _openTitle(InterestStack stack, InterestStackEntry entry) async {
    if (_openingId != null) return;
    setState(() => _openingId = entry.malId);
    try {
      final buildTitle = widget.titleBuilder;
      if (buildTitle != null) {
        await Navigator.push<void>(
          context,
          MaterialPageRoute(builder: (_) => buildTitle(stack, entry)),
        );
        return;
      }
      final media = await widget.service.resolveMedia(
        entry,
        anime: stack.anime,
        showAdultContent: widget.showAdultContent,
      );
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      if (media == null) {
        _notify('No matching title was found on AniList.');
        return;
      }
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) =>
              MediaDetailScreen(mediaId: media.id, initialItem: media),
        ),
      );
    } catch (_) {
      if (mounted) _notify('Couldn’t open this title on AniList. Try again.');
    } finally {
      if (mounted) setState(() => _openingId = null);
    }
  }

  void _notify(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(ThadamSnackBar(content: Text(message)));
  }

  Future<void> _openSource(InterestStack stack) async {
    try {
      if (await launchUrl(stack.source, mode: LaunchMode.externalApplication))
        return;
    } catch (_) {
      // The platform can reject external links.
    }
    if (mounted) _notify('Couldn’t open MyAnimeList.');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Interest stack')),
    body: SafeArea(
      top: false,
      child: FutureBuilder<InterestStack>(
        future: _details,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: ThadamSpinner());
          }
          if (snapshot.hasError) {
            return Center(
              child: TextButton(
                onPressed: () => setState(() => _details = _load()),
                child: const Text('Couldn’t load this stack. Retry'),
              ),
            );
          }
          return _buildDetails(snapshot.requireData);
        },
      ),
    ),
  );

  Widget _buildDetails(InterestStack stack) {
    final colors = context.thadamColors;
    final theme = Theme.of(context).textTheme;
    final entries = stack.entries;
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: Color.lerp(colors.surface, colors.accent, 0.10),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: colors.border),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Flexible(
                          child: StackCovers(
                            anime: stack.anime,
                            entries: entries,
                            large: true,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(stack.title, style: theme.titleLarge),
                              if (stack.author.isNotEmpty)
                                Text(
                                  '@${stack.author}',
                                  style: theme.bodySmall,
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  '${stack.anime ? 'Anime' : 'Manga'} · ${stack.countLabel} · ${stack.restacks} restacks',
                  style: theme.bodyMedium?.copyWith(color: colors.textMuted),
                ),
                if (stack.description.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  SelectableText(stack.description, style: theme.bodyMedium),
                ],
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => _openSource(stack),
                  icon: const Icon(LucideIcons.external_link, size: 17),
                  label: const Text('Open on MyAnimeList'),
                ),
                if (entries.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Titles in this stack',
                          style: theme.titleMedium,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Grid view',
                        isSelected: _grid,
                        onPressed: () => setState(() => _grid = true),
                        icon: const Icon(Icons.grid_view_rounded),
                        selectedIcon: Icon(
                          Icons.grid_view_rounded,
                          color: colors.accent,
                        ),
                      ),
                      IconButton(
                        tooltip: 'List view',
                        isSelected: !_grid,
                        onPressed: () => setState(() => _grid = false),
                        icon: const Icon(Icons.view_list_rounded),
                        selectedIcon: Icon(
                          Icons.view_list_rounded,
                          color: colors.accent,
                        ),
                      ),
                    ],
                  ),
                ] else
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Text('This stack has no available titles.'),
                  ),
              ],
            ),
          ),
        ),
        if (entries.isNotEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            sliver: _grid
                ? SliverGrid.builder(
                    gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent:
                          100 + MediaQuery.textScalerOf(context).scale(52),
                      childAspectRatio: 0.61,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 12,
                    ),
                    itemCount: entries.length,
                    itemBuilder: (_, index) =>
                        _buildEntry(stack, entries[index]),
                  )
                : SliverList.separated(
                    itemCount: entries.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (_, index) =>
                        _buildEntry(stack, entries[index]),
                  ),
          ),
      ],
    );
  }

  Widget _buildEntry(InterestStack stack, InterestStackEntry entry) {
    final theme = Theme.of(context).textTheme;
    final englishTitle = entry.englishTitle;
    final title =
        SettingsManager().defaultTitleLanguage == TitleLanguage.english &&
            englishTitle != null &&
            englishTitle.isNotEmpty
        ? englishTitle
        : entry.title;
    final metadata = [
      if (entry.format case final format?) format,
      if (entry.authorScore case final score?) 'Curator score $score/10',
    ].join(' · ');
    final opening = _openingId == entry.malId;
    final onTap = _openingId == null ? () => _openTitle(stack, entry) : null;
    if (!_grid) {
      return ListTile(
        contentPadding: EdgeInsets.zero,
        leading: SizedBox(
          width: 37,
          height: 52,
          child: StackCover(url: entry.cover),
        ),
        title: Text(title),
        subtitle: metadata.isEmpty ? null : Text(metadata),
        trailing: opening
            ? const ThadamSpinner(size: 18)
            : const Icon(LucideIcons.chevron_right),
        onTap: onTap,
      );
    }
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                StackCover(url: entry.cover),
                if (opening)
                  ColoredBox(
                    color: context.thadamColors.scrim,
                    child: const Center(child: ThadamSpinner(size: 20)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 5),
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.titleSmall,
          ),
          if (metadata.isNotEmpty)
            Text(
              metadata,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.bodySmall?.copyWith(
                color: context.thadamColors.textMuted,
              ),
            ),
        ],
      ),
    );
  }
}
