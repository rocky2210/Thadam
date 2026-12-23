part of 'shell.dart';

extension _ExtraTabs on _DetailsState {
  Future<void> external(String? value) async {
    final uri = Uri.tryParse(value ?? '');
    if (uri != null && uri.scheme == 'https' && uri.host.isNotEmpty) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Widget supplement(
    Widget Function(Metadata) buildBody, {
    bool inline = false,
  }) => FutureBuilder<Metadata>(
    future: extra,
    builder: (context, s) {
      if (s.hasError) return _retry(reloadExtra);
      if (!s.hasData) {
        return inline
            ? const SizedBox.shrink()
            : const Center(child: ThadamSpinner());
      }
      return buildBody(s.requireData);
    },
  );

  Widget collection(
    String name,
    int length,
    Widget Function(int, bool) card, {
    bool wide = false,
    Widget? empty,
  }) {
    if (length == 0) {
      return empty ?? const Center(child: Text('No titles available'));
    }
    final grid = grids[name] ?? true;
    return CustomScrollView(
      key: PageStorageKey((name, grid)),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '$length ${length == 1 ? 'result' : 'results'}',
                    style: TextStyle(color: context.thadamColors.textMuted),
                  ),
                ),
                ThadamIconToggle(
                  first: (LucideIcons.layout_grid, 'Cards'),
                  second: (LucideIcons.list, 'List'),
                  firstSelected: grid,
                  onChanged: (value) => updateView(() => grids[name] = value),
                ),
              ],
            ),
          ),
        ),
        if (grid)
          SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: SliverGrid.builder(
              gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: wide ? 300 : 164,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                mainAxisExtent: wide ? 196 : 218,
              ),
              itemCount: length,
              itemBuilder: (_, i) => card(i, true),
            ),
          )
        else
          SliverList.builder(
            itemCount: length,
            itemBuilder: (_, i) => card(i, false),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 18)),
      ],
    );
  }

  Widget progress(TitleData t) {
    final e = simkl.entry(t);
    final runtime = integer(t.raw['runtime']);
    final total = t.media.episodes ?? e?.title.media.episodes;
    final count = e?.count ?? 0;
    final minutes = (runtime ?? 0) * count;
    return detailInfoCards(context.thadamColors, 'Episodes & progress', [
      ('Episodes watched', total == null ? '$count' : '$count / $total'),
      if (e?.seasonProgress != null) ('Last episode', e!.seasonProgress!),
      if (e?.raw['next_to_watch'] != null)
        ('Next episode', e!.raw['next_to_watch'].toString()),
      if (minutes > 0) ('Time watched', '${minutes ~/ 60}h ${minutes % 60}m'),
      if (total != null && total > count)
        ('Remaining', '${total - count} episodes'),
    ]);
  }

  Widget chips(String label, List<Widget> items) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTypography.display(
            color: context.thadamColors.text,
            fontSize: 16,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(spacing: 6, runSpacing: 6, children: items),
      ],
    ),
  );
  Widget link(String name, String url, {bool play = false}) =>
      ThadamOutlineChip(
        compact: true,
        icon: play ? LucideIcons.play : LucideIcons.external_link,
        label: name,
        onTap: () => external(url),
      );

  Widget moreInfo(TitleData t, Metadata d) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (d.production.isNotEmpty)
        detailInfoCards(context.thadamColors, 'Production', [
          for (final group in d.production.entries)
            (group.key, group.value.join(', ')),
        ]),
      if (d.keywords.isNotEmpty)
        chips('Keywords', [
          for (final keyword in d.keywords)
            ThadamOutlineChip(compact: true, label: keyword),
        ]),
      if (d.links.isNotEmpty)
        chips('External links', [
          for (final e in d.links.entries) link(e.key, e.value),
        ]),
      if (d.sources.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          child: Text(
            'Additional data from ${d.sources.join(', ')}',
            style: TextStyle(
              color: context.thadamColors.textMuted,
              fontSize: 12,
            ),
          ),
        ),
      if (d.failed) _retry(reloadExtra),
    ],
  );

  Widget stats(TitleData t) {
    final c = context.thadamColors;
    final users = t.raw['users_stats'];
    final ratings = t.raw['ratings'];
    final local = MaterialLocalizations.of(context);
    final distribution = [
      if (users is Map)
        for (final status in t.kind.statuses)
          if (users[status == 'plantowatch' ? 'plan_to_watch' : status] != null)
            (
              label: statusLabels[status]!,
              count:
                  integer(
                    users[status == 'plantowatch' ? 'plan_to_watch' : status],
                  ) ??
                  0,
              color: c.forStatus(statusKeys[status]!),
            ),
    ];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        statCards([
          if (users is Map && users['total'] != null)
            statCard(
              c,
              LucideIcons.users,
              local.formatDecimal(integer(users['total']) ?? 0),
              'Members',
            ),
          if (t.raw['rank'] != null)
            statCard(
              c,
              LucideIcons.trophy,
              "#${t.raw['rank']}",
              'Rank',
              iconColor: c.star,
            ),
          if (t.raw['droprate'] != null)
            statCard(
              c,
              LucideIcons.trending_down,
              t.raw['droprate'].toString(),
              'Drop rate',
              iconColor: c.error,
            ),
        ]),
        if (distribution.isNotEmpty) ...[
          const SizedBox(height: 22),
          statDistribution(context, distribution),
        ],
        if (ratings is Map) ...[
          _heading(context, 'Ratings'),
          for (final r in ratings.entries)
            if (r.value is Map && r.value['rating'] != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Text(r.key.toString().toUpperCase()),
                        const Spacer(),
                        if (r.value['votes'] != null)
                          Text(
                            "${r.value['votes']} votes  ",
                            style: TextStyle(color: c.textMuted, fontSize: 12),
                          ),
                        Icon(LucideIcons.star, color: c.star, size: 15),
                        Text(" ${r.value['rating']}"),
                      ],
                    ),
                    const SizedBox(height: 7),
                    LinearProgressIndicator(
                      value:
                          ((double.tryParse("${r.value['rating']}") ?? 0) / 10)
                              .clamp(0, 1),
                      color: c.star,
                      backgroundColor: c.surfaceRaised,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ],
                ),
              ),
        ],
      ],
    );
  }

  Widget videos(TitleData t) {
    final c = context.thadamColors;
    final items = rows(t.raw['trailers'])
        .where(
          (r) => RegExp(r'^[a-zA-Z0-9_-]{11}$').hasMatch("${r['youtube']}"),
        )
        .toList();
    return collection(
      'Videos',
      items.length,
      (i, grid) {
        final v = items[i];
        final id = v['youtube'];
        final thumb = Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: CachedNetworkImage(
                imageUrl: 'https://i.ytimg.com/vi/$id/hqdefault.jpg',
                fit: BoxFit.cover,
                errorWidget: (_, _, _) => ColoredBox(color: c.surfaceRaised),
              ),
            ),
            const CircleAvatar(
              backgroundColor: Colors.black54,
              child: Icon(Icons.play_arrow_rounded, color: Colors.white),
            ),
          ],
        );
        final caption = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              v['name'] ?? 'Trailer',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.sans(
                color: c.text,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              v['type'] ?? 'YouTube',
              maxLines: 1,
              style: TextStyle(color: c.textMuted, fontSize: 12),
            ),
          ],
        );
        return Card(
          clipBehavior: Clip.antiAlias,
          color: c.minimal ? Colors.transparent : c.surface,
          elevation: 0,
          margin: grid
              ? EdgeInsets.zero
              : const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
          child: InkWell(
            onTap: () => external('https://www.youtube.com/watch?v=$id'),
            child: grid
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: thumb),
                      Padding(
                        padding: const EdgeInsets.all(10),
                        child: caption,
                      ),
                    ],
                  )
                : Row(
                    children: [
                      SizedBox(width: 116, height: 80, child: thumb),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: caption,
                        ),
                      ),
                    ],
                  ),
          ),
        );
      },
      wide: true,
      empty: const Center(child: Text('No videos available')),
    );
  }

  Widget fallback(Metadata d, String message, String path, String action) =>
      Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message),
            if (d.links['IMDb'] != null)
              TextButton(
                onPressed: () => external('${d.links['IMDb']}$path/'),
                child: Text(action),
              ),
            if (d.failed) _retry(reloadExtra),
          ],
        ),
      );

  Widget cast(TitleData t, Metadata d) => collection(
    'Cast',
    d.cast.length,
    (i, grid) {
      final actor = d.cast[i];
      return detailPersonCard(
        context.thadamColors,
        name: actor.name,
        image: actor.image,
        grid: grid,
        subtitle: actor.role,
        onTap: () => external(
          actor.url ??
              Uri.https('www.imdb.com', '/find/', {
                'q': actor.name,
                's': 'nm',
              }).toString(),
        ),
      );
    },
    empty: fallback(
      d,
      'No cast available',
      'fullcredits',
      'Full credits on IMDb',
    ),
  );

  Widget watch(TitleData t, Metadata d) {
    final local = View.of(context).platformDispatcher.locale.countryCode;
    final countries = d.providers.keys.toList()..sort();
    final selected = countries.contains(region)
        ? region
        : (countries.contains(local) ? local : null);
    final options = d.providers[selected];
    final justWatch = Uri.https('www.justwatch.com', '/search', {'q': t.title});
    return ListView(
      padding: const EdgeInsets.only(top: 16),
      children: [
        if (d.streams.isNotEmpty)
          chips('Watch online', [
            for (final e in d.streams.entries) link(e.key, e.value, play: true),
          ]),
        if (countries.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: DropdownButton<String>(
              isExpanded: true,
              hint: const Text('Select country or region'),
              value: selected,
              items: [
                for (final code in countries)
                  DropdownMenuItem(value: code, child: Text(code)),
              ],
              onChanged: (v) => updateView(() => region = v),
            ),
          ),
        if (options != null && options['link'] != null)
          for (final group in const {
            'flatrate': 'Stream',
            'free': 'Free',
            'ads': 'With ads',
            'rent': 'Rent',
            'buy': 'Buy',
          }.entries)
            if (rows(options[group.key]).isNotEmpty)
              chips(group.value, [
                for (final p in rows(options[group.key]))
                  link(p['provider_name'], options['link'], play: true),
              ]),
        ListTile(
          leading: const Icon(LucideIcons.search),
          title: const Text('Search JustWatch'),
          subtitle: Text(
            countries.isEmpty
                ? 'Check availability in your region'
                : 'Provider data by JustWatch via TMDB',
          ),
          onTap: () => external(justWatch.toString()),
        ),
        if (d.failed) _retry(reloadExtra),
      ],
    );
  }

  Widget reviews(TitleData t, Metadata d) {
    final c = context.thadamColors;
    if (d.reviews.isEmpty) {
      return fallback(
        d,
        'No reviews available',
        'reviews',
        'Read reviews on IMDb',
      );
    }
    return ListView.builder(
      itemCount: d.reviews.length,
      itemBuilder: (context, i) {
        final review = d.reviews[i];
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          decoration: BoxDecoration(
            color: c.minimal ? null : c.surface,
            borderRadius: c.minimal ? null : BorderRadius.circular(12),
            border: c.minimal
                ? Border(bottom: BorderSide(color: c.border))
                : Border.all(color: c.border),
          ),
          child: ExpansionTile(
            shape: const Border(),
            leading: Icon(LucideIcons.message_square, color: c.accent),
            title: Text(review.author),
            subtitle: Text(review.source),
            childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            children: [
              SelectableText(review.body),
              if (review.url != null)
                TextButton(
                  onPressed: () => external(review.url),
                  child: const Text('Open review'),
                ),
            ],
          ),
        );
      },
    );
  }
}
