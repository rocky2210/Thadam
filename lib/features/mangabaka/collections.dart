part of 'shell.dart';

class _Lists extends StatelessWidget {
  const _Lists();
  Future<void> create(BuildContext context) async {
    String name = '';
    bool private = false;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: const Text('New list'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                autofocus: true,
                decoration: const InputDecoration(labelText: 'List name'),
                maxLength: 255,
                onChanged: (v) => name = v.trim(),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Private'),
                value: private,
                onChanged: (v) => update(() => private = v),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                if (name.isNotEmpty) Navigator.pop(ctx, true);
              },
              child: const Text('Create'),
            ),
          ],
        ),
      ),
    );
    if (accepted != true || !context.mounted) return;
    try {
      await mangaBaka.request(
        '/v2/my/library/lists',
        method: 'POST',
        body: {'name': name, 'is_private': private},
      );
      mangaBaka.revision.value++;
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(problem(e))));
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: _bar(context, 'My Lists', [
      IconButton(
        tooltip: 'Create list',
        icon: const Icon(LucideIcons.plus),
        onPressed: () => create(context),
      ),
    ]),
    body: ValueListenableBuilder(
      valueListenable: mangaBaka.revision,
      builder: (_, rev, _) => _Load(
        key: ValueKey(rev),
        mangaBaka.lists,
        (lists, refresh) => ThadamRefreshIndicator(
          onRefresh: refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              if (lists.isEmpty)
                const Padding(
                  padding: _padding,
                  child: Text('Create a list to organize your library.'),
                )
              else
                SettingsGroup(
                  title: 'MANGABAKA',
                  children: [
                    for (final list in lists)
                      SettingsTile(
                        icon: list['is_private'] == true
                            ? LucideIcons.lock
                            : LucideIcons.list,
                        title: list['name'],
                        subtitle: '${list['series_count']} titles',
                        onTap: () =>
                            _open(context, _Catalog(library: true, list: list)),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Stacks extends StatelessWidget {
  const _Stacks();
  @override
  Widget build(BuildContext context) {
    const groups = {'': 'Created', '/saved': 'Saved', '/followed': 'Following'};
    return DefaultTabController(
      length: groups.length,
      child: Builder(
        builder: (context) => Scaffold(
          appBar: _bar(context, 'My Stacks'),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: ThadamListTabBar(
                  controller: DefaultTabController.of(context),
                  statuses: groups.keys.toList(),
                  statusLabels: groups,
                ),
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    for (final suffix in groups.keys)
                      _Pages(
                        path: '/v2/my/stacks$suffix',
                        query: _ratings,
                        tile: (stack) {
                          final cover = rows(stack['covers']).firstOrNull;
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: cover == null
                                ? const Icon(LucideIcons.layers)
                                : _poster({
                                    ...cover,
                                    'content_rating': stack['content_rating'],
                                  }, width: 38),
                            title: Text(stack['title']),
                            subtitle: Text(
                              "${stack['entry_count']} titles · ${stack['visibility']}",
                            ),
                            trailing: const Icon(
                              LucideIcons.chevron_right,
                              size: 16,
                            ),
                            onTap: () => _open(
                              context,
                              _StackDetails(stack, suffix.isEmpty),
                            ),
                          );
                        },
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
}

class _StackDetails extends StatelessWidget {
  final Json stack;
  final bool owned;
  const _StackDetails(this.stack, this.owned);
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: _bar(context, stack['title']),
    body: _Load(
      () => mangaBaka.data("/v2/${owned ? 'my/' : ''}stacks/${stack['id']}"),
      (data, reload) {
        final entries = rows(
          data['entries'],
        ).where((e) => e['series'] != null && _allowed(e['series'])).toList();
        return ThadamRefreshIndicator(
          onRefresh: reload,
          child: ListView.builder(
            padding: _padding,
            physics: const AlwaysScrollableScrollPhysics(),
            itemCount: entries.length + 1,
            itemBuilder: (context, i) {
              if (i == 0) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (data['description'] != null)
                      _markdown(data['description']),
                    _heading(context, '${entries.length} titles'),
                  ],
                );
              }
              return _card(context, entries[i - 1], grid: false);
            },
          ),
        );
      },
    ),
  );
}

class _Profile extends StatefulWidget {
  const _Profile();
  @override
  State<_Profile> createState() => _ProfileState();
}

class _ProfileState extends State<_Profile> {
  int version = 0;
  Future<Json> profile() async {
    final parts = await Future.wait([
      mangaBaka.data('/v1/my/profile'),
      mangaBaka.data('/v2/my/profile'),
    ]);
    return {...parts.first, ...parts.last};
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.thadamColors.background,
    appBar: _bar(context, 'Profile', [
      if (mangaBaka.connected)
        IconButton(
          tooltip: 'Refresh profile',
          icon: const Icon(LucideIcons.refresh_cw),
          onPressed: () => setState(() => version++),
        ),
      IconButton(
        tooltip: 'Settings',
        icon: const Icon(LucideIcons.settings),
        onPressed: () => _open(context, const SettingsHubScreen()),
      ),
    ]),
    body: !mangaBaka.connected
        ? _connect(context)
        : _Load(key: ValueKey(version), profile, (user, reload) {
            final banner = object(user['banner']);
            final url = banner['cropped_url'] ?? banner['url'];
            final rating = object(banner['series'] ?? banner);
            return ThadamRefreshIndicator(
              onRefresh: reload,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.only(bottom: 110),
                children: [
                  if (url != null && _allowed(rating))
                    ThadamMediaImage(
                      imageUrl: url,
                      isAdult: _adult(rating),
                      height: 145,
                      fit: BoxFit.cover,
                      errorWidget: (_, _, _) => const SizedBox.shrink(),
                    ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 35,
                          backgroundImage: user['picture'] == null
                              ? null
                              : NetworkImage(user['picture']),
                          child: user['picture'] == null
                              ? const Icon(LucideIcons.user)
                              : null,
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _heading(
                                context,
                                user['nickname'] ??
                                    user['preferred_username'] ??
                                    'MangaBaka',
                              ),
                              Text(
                                user['preferred_username'] == null
                                    ? 'MangaBaka'
                                    : '@${user['preferred_username']}',
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (user['bio'] != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: _markdown(user['bio']),
                    ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: IntrinsicHeight(
                      child: Row(
                        spacing: 8,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: ProfileShortcut(
                              icon: LucideIcons.list,
                              title: 'My Lists',
                              subtitle: 'Organize your library',
                              onTap: () => _open(context, const _Lists()),
                            ),
                          ),
                          Expanded(
                            child: ProfileShortcut(
                              icon: LucideIcons.layers,
                              title: 'My Stacks',
                              subtitle: 'Created, saved and followed',
                              onTap: () => _open(context, const _Stacks()),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SettingsGroup(
                    title: 'ACCOUNT & APP',
                    children: [
                      SettingsTile(
                        icon: LucideIcons.user,
                        title: 'MangaBaka account',
                        subtitle: 'Manage connection or switch provider',
                        onTap: () =>
                            _open(context, const AccountsSettingsScreen()),
                      ),
                      SettingsTile(
                        icon: LucideIcons.settings,
                        title: 'App Preferences',
                        onTap: () => _open(context, const SettingsHubScreen()),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }),
  );
}
