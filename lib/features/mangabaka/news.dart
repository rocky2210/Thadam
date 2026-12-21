part of 'shell.dart';

bool _allowedNews(Json item) => rows(item['series']).every(_allowed);

EditorialEntry _newsEntry(Json item) {
  final series = rows(
    item['series'],
  ).where((s) => _cover(s).isNotEmpty).firstOrNull;
  final author = (item['author'] as String?)?.trim();
  final source = editorialWebUri(item['url']);
  return EditorialEntry(
    id: item['id'],
    title: item['title'],
    author: author == null || author.isEmpty ? 'Anime News Network' : author,
    publishedAt: DateTime.tryParse(
      item['published_at'] ?? item['created_at'] ?? '',
    )?.toLocal(),
    image: series == null ? null : editorialWebUri(_cover(series)),
    isAdult: series != null && _adult(series),
    source: source,
  );
}

void _openNews(BuildContext context, EditorialEntry entry) {
  final url = entry.source;
  if (url == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      ThadamSnackBar(content: const Text('This article is unavailable.')),
    );
    return;
  }
  _open(context, _NewsReader(url.replace(scheme: 'https')));
}

Widget _newsCard(BuildContext context, Json item) {
  final entry = _newsEntry(item);
  return EditorialCard(entry: entry, onTap: () => _openNews(context, entry));
}

class _NewsPage extends StatelessWidget {
  const _NewsPage();

  Future<EditorialPage> _load(String type, int page) async {
    final response = await mangaBaka.request(
      '/v2/news',
      query: {'page': '$page', 'type': type},
    );
    final items = rows(response['data']);
    return EditorialPage(
      entries: items.where(_allowedNews).map(_newsEntry).toList(),
      hasNextPage: items.isNotEmpty && response['pagination']?['next'] != null,
    );
  }

  @override
  Widget build(BuildContext context) => EditorialTabs(
    title: 'News',
    feeds: [
      for (final (type, label) in const [
        ('default', 'News'),
        ('review', 'Reviews'),
        ('releases', 'Releases'),
      ])
        EditorialFeedList(
          label: label,
          fetch: (page, _) => _load(type, page),
          open: _openNews,
        ),
    ],
  );
}

class _NewsReader extends StatefulWidget {
  const _NewsReader(this.url);
  final Uri url;
  @override
  State<_NewsReader> createState() => _NewsReaderState();
}

class _NewsReaderState extends State<_NewsReader> {
  WebViewController? controller;
  bool failed = false;
  int progress = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _fail() {
    if (mounted) setState(() => failed = true);
  }

  Future<void> _load() async {
    try {
      final web = WebViewController();
      controller = web;
      await web.setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            final uri = editorialWebUri(request.url);
            if (uri == null || uri.scheme != 'https') {
              return NavigationDecision.prevent;
            }
            if (request.isMainFrame &&
                uri.host != widget.url.host &&
                uri.host != 'animenewsnetwork.com' &&
                !uri.host.endsWith('.animenewsnetwork.com')) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  ThadamSnackBar(
                    content: const Text(
                      'This link leads outside the news reader.',
                    ),
                  ),
                );
              }
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
          onProgress: (value) {
            if (mounted && controller == web && value != progress) {
              setState(() => progress = value);
            }
          },
          onPageFinished: (_) {
            if (mounted && controller == web) setState(() => progress = 100);
          },
          onWebResourceError: (error) {
            if (controller == web && error.isForMainFrame == true) _fail();
          },
        ),
      );
      if (!mounted) return;
      await web.loadRequest(widget.url);
    } catch (_) {
      _fail();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('News'),
          Text(
            widget.url.host,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: context.thadamColors.textMuted,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    ),
    body: SafeArea(
      top: false,
      child: failed
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Could not load this article.'),
                  TextButton(
                    onPressed: () {
                      setState(() {
                        failed = false;
                        progress = 0;
                      });
                      _load();
                    },
                    child: const Text('Try again'),
                  ),
                ],
              ),
            )
          : Stack(
              children: [
                if (controller case final web?)
                  Positioned.fill(child: WebViewWidget(controller: web)),
                if (progress < 100)
                  LinearProgressIndicator(
                    value: progress == 0 ? null : progress / 100,
                  ),
              ],
            ),
    ),
  );
}
