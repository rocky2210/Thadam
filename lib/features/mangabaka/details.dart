part of 'shell.dart';

void _link(String? value) {
  final uri = Uri.tryParse(value ?? '');
  if (uri != null && uri.scheme == 'https' && uri.host.isNotEmpty) {
    launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

Widget _markdown(String value) => MarkdownBody(
  data: value,
  onTapLink: (_, url, _) => _link(url),
  imageBuilder: (_, _, alt) => Text(alt ?? ''),
);

class _Details extends StatelessWidget {
  final Json preview;
  const _Details(this.preview);
  @override
  Widget build(BuildContext context) {
    final id = preview['id'] as int;
    return Scaffold(
      backgroundColor: context.thadamColors.background,
      appBar: _bar(context, 'Details', [
        if (preview['canonical_url'] != null)
          IconButton(
            tooltip: 'Open MangaBaka',
            icon: const Icon(LucideIcons.external_link),
            onPressed: () => _link(preview['canonical_url']),
          ),
      ]),
      body: _Load(
        () => mangaBaka.data('/v2/series/$id', query: {'schema': 'full'}),
        (series, refresh) {
          if (!_allowed(series)) {
            return const Center(child: Text('Hidden by content settings'));
          }
          final tags = rows(
            series['tags'],
          ).where((t) => t['is_spoiler'] != true && _allowed(t));
          final published = object(series['published']);
          final facts = {
            'Authors': (series['authors'] as List?)?.join(', '),
            'Artists': (series['artists'] as List?)?.join(', '),
            'Chapters': series['total_chapters'],
            'Volumes': series['final_volume'],
            'Started': published['start_date'],
            'Ended': published['end_date'],
            'Language': series['original_language'],
            'Content rating': series['content_rating'],
            'Publishers': rows(
              series['publishers'],
            ).map((p) => p['name']).whereType<String>().toSet().join(', '),
            'Anime adaptation': series['anime']?['exists'] == true
                ? 'Yes'
                : null,
          };
          final relations = rows(series['relationships']);
          final links = rows(series['links']);
          return ThadamRefreshIndicator(
            onRefresh: refresh,
            child: ListView(
              padding: _padding,
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _poster(series, width: 112),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _heading(context, _title(series)),
                          Text(
                            [
                              _formats[series['type']],
                              _publication[series['status']],
                            ].whereType<String>().join(' · '),
                          ),
                          if (series['rating'] != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: Row(
                                children: [
                                  Icon(
                                    LucideIcons.star,
                                    size: 16,
                                    color: context.thadamColors.accent,
                                  ),
                                  Text(
                                    " ${(series['rating'] as num).toStringAsFixed(1)} / 100",
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                ListenableBuilder(
                  listenable: Listenable.merge([mangaBaka, mangaBaka.revision]),
                  builder: (context, _) {
                    if (!mangaBaka.connected) return _connect(context);
                    return _Load(
                      key: ValueKey((
                        mangaBaka.generation,
                        mangaBaka.revision.value,
                      )),
                      () async => (entry: await mangaBaka.entry(id)),
                      (result, reload) {
                        final entry = result.entry;
                        return FilledButton.icon(
                          icon: Icon(
                            entry == null
                                ? LucideIcons.plus
                                : LucideIcons.pencil,
                          ),
                          label: Text(
                            entry == null
                                ? 'Add to library'
                                : "${_states[entry['state']]} · Ch. ${entry['progress_chapter'] ?? 0} · Edit",
                          ),
                          onPressed: () => showModalBottomSheet<void>(
                            context: context,
                            isScrollControlled: true,
                            useSafeArea: true,
                            showDragHandle: true,
                            builder: (_) => _Editor(series, entry),
                          ),
                        );
                      },
                    );
                  },
                ),
                if (tags.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final tag in tags)
                          ThadamOutlineChip(label: tag['name'], compact: true),
                      ],
                    ),
                  ),
                if (series['description'] != null) ...[
                  _heading(context, 'Synopsis'),
                  _markdown(series['description']),
                ],
                _heading(context, 'Information'),
                for (final fact in facts.entries)
                  if (fact.value != null && fact.value != '')
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 125,
                            child: Text(
                              fact.key,
                              style: TextStyle(
                                color: context.thadamColors.textMuted,
                              ),
                            ),
                          ),
                          Expanded(child: Text(fact.value.toString())),
                        ],
                      ),
                    ),
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: const Text('Alternative titles'),
                  children: [
                    for (final title in rows(series['titles']))
                      ListTile(
                        title: Text(title['title']),
                        subtitle: Text(title['language']),
                      ),
                  ],
                ),
                if (relations.isNotEmpty) _Relations(relations),
                if (links.isNotEmpty)
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: const Text('External links'),
                    children: [
                      for (final link in links)
                        ListTile(
                          title: Text(
                            link['name_display'] ?? link['name'] ?? link['url'],
                          ),
                          trailing: const Icon(LucideIcons.external_link),
                          onTap: () => _link(link['url']),
                        ),
                    ],
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Relations extends StatefulWidget {
  final List<Json> relations;
  const _Relations(this.relations);
  @override
  State<_Relations> createState() => _RelationsState();
}

class _RelationsState extends State<_Relations> {
  bool expanded = false;
  @override
  Widget build(BuildContext context) {
    final ids = {
      for (final relation in widget.relations)
        relation['to_series_id'].toString(): relation['relation_type'],
    };
    final keys = ids.keys.toList();
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      title: const Text('Related titles'),
      onExpansionChanged: (v) => setState(() => expanded = v),
      children: [
        if (expanded)
          for (int i = 0; i < keys.length; i += 50)
            _Load(
              () => mangaBaka.request(
                '/v2/series/batch',
                query: {'id': keys.skip(i).take(50).toList()},
              ),
              (result, reload) => Column(
                children: [
                  for (final item in rows(result['data']).where(_allowed))
                    _card(context, {
                      'series': item,
                      'note': ids[item['id'].toString()]?.toString().replaceAll(
                        '_',
                        ' ',
                      ),
                    }, grid: false),
                ],
              ),
            ),
      ],
    );
  }
}
