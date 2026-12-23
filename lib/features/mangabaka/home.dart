part of 'shell.dart';

class _Home extends StatefulWidget {
  const _Home(this.library);
  final _LibraryStore library;
  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  final requests = <String, Future<List<Json>>>{};

  Future<List<Json>> fetch(String section) async {
    final result = await mangaBaka.request(
      section == 'stacks' ? '/v2/stacks' : '/v2/series/search',
      query: {
        ..._ratings,
        ...switch (section) {
          'stacks' => {'limit': '4'},
          'featured' => {'sort_by': 'trending_7d', 'limit': '8'},
          _ => {'type': section, 'sort_by': 'popularity_desc', 'limit': '12'},
        },
      },
    );
    return rows(result['data']).where(_allowed).toList();
  }

  Future<void> refresh() async {
    final sections = requests.keys.toList();
    setState(() {
      for (final section in sections) {
        requests[section] = fetch(section);
      }
    });
    try {
      await Future.wait(requests.values);
    } catch (_) {
      // Each section shows its own retry action.
    }
  }

  // Load rails as they approach the viewport. Keep the results when scrolling back.
  Widget section(String name, Widget Function(List<Json>) content) {
    final placeholderHeight = name == 'stacks' ? 150.0 : 210.0;
    late final sectionBody = FutureBuilder<List<Json>>(
      future: requests.putIfAbsent(name, () => fetch(name)),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return SliverToBoxAdapter(
            child: _retry(
              snapshot.error,
              () => setState(() {
                requests[name] = fetch(name);
              }),
            ),
          );
        }
        final items = snapshot.data;
        if (items == null) {
          return SliverToBoxAdapter(
            child: name == 'featured'
                ? HomeShimmer(colors: context.thadamColors)
                : SizedBox(
                    height: placeholderHeight,
                    child: const Center(child: ThadamSpinner(size: 20)),
                  ),
          );
        }
        if (items.isEmpty) {
          return SliverToBoxAdapter(
            child: name == 'featured'
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      name == 'stacks'
                          ? 'No public stacks yet.'
                          : 'No titles found.',
                    ),
                  ),
          );
        }
        return content(items);
      },
    );
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        if (constraints.remainingCacheExtent <= 0 &&
            !requests.containsKey(name)) {
          return SliverToBoxAdapter(child: SizedBox(height: placeholderHeight));
        }
        return sectionBody;
      },
    );
  }

  void openTitle(List<Json> items, MediaItem item) =>
      _open(context, _Details(items.firstWhere((s) => s['id'] == item.id)));

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    return Scaffold(
      backgroundColor: colors.background,
      body: ThadamRefreshIndicator(
        onRefresh: refresh,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            HomeAppBar(
              actions: [
                IconButton(
                  tooltip: 'Settings',
                  visualDensity: VisualDensity.compact,
                  style: IconButton.styleFrom(
                    foregroundColor: colors.textMuted,
                    minimumSize: const Size(34, 34),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  icon: const Icon(LucideIcons.settings, size: 17),
                  onPressed: () => _open(context, const SettingsHubScreen()),
                ),
              ],
            ),
            section(
              'featured',
              (items) => SliverToBoxAdapter(
                child: FeaturedCarousel(
                  items: items.map(_item).toList(),
                  onTap: (item) => openTitle(items, item),
                ),
              ),
            ),
            section(
              'stacks',
              (stacks) => SliverToBoxAdapter(
                child: HomeStackSection(
                  title: 'Public stacks',
                  onBrowse: () =>
                      _open(context, const _FeedPage(_SeriesSection.stacks)),
                  child: HomeStackGrid(
                    children: [
                      for (final stack in stacks)
                        StackSummaryCard(
                          title: stack['title'],
                          subtitle: stack['entry_count'] == 1
                              ? '1 title'
                              : "${stack['entry_count']} titles",
                          compact: true,
                          preview: _stackCovers(stack),
                          onTap: () =>
                              _open(context, _StackDetails(stack, false)),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            for (final format in _formats.entries.take(5)) ...[
              HomeSectionHeader(
                format.value.toUpperCase(),
                onTap: () => _open(
                  context,
                  _Catalog(
                    initialType: format.key,
                    browseStore: widget.library,
                  ),
                ),
              ),
              section(
                format.key,
                (items) => HomeMediaRail(
                  items: items.map(_item).toList(),
                  onTap: (item) => openTitle(items, item),
                ),
              ),
            ],
            SliverToBoxAdapter(
              child: SizedBox(height: context.bottomBarPadding),
            ),
          ],
        ),
      ),
    );
  }
}
