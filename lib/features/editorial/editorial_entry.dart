enum EditorialFeed {
  news('News', 'news'),
  articles('Articles', 'articles');

  const EditorialFeed(this.label, this.endpoint);

  final String label;
  final String endpoint;
}

class EditorialEntry {
  const EditorialEntry({
    required this.id,
    required this.title,
    this.author,
    this.publishedAt,
    this.excerpt,
    this.image,
    this.source,
    this.isAdult = false,
  });

  final bool isAdult;
  EditorialEntry.fromJson(Map<String, dynamic> json)
    : isAdult = false,
      id = json['mal_id'] as int,
      title = (json['title'] as String).trim(),
      author = _text(json['author_username']),
      publishedAt = DateTime.tryParse(
        _text(json['date']) ?? _text(json['published_at']) ?? '',
      )?.toLocal(),
      excerpt = _text(json['excerpt']) ?? _text(json['summary']),
      image = editorialWebUri(_text(json['images']?['jpg']?['image_url'])),
      source = editorialWebUri(_text(json['url']));

  final int id;
  final String title;
  final String? author;
  final DateTime? publishedAt;
  final String? excerpt;
  final Uri? image;
  final Uri? source;
}

class EditorialPage {
  const EditorialPage({required this.entries, required this.hasNextPage});

  EditorialPage.fromJson(Map<String, dynamic> json)
    : entries = (json['data'] as List)
          .cast<Map<String, dynamic>>()
          .map(EditorialEntry.fromJson)
          .toList(growable: false),
      hasNextPage = json['pagination']['has_next_page'] as bool;

  final List<EditorialEntry> entries;
  final bool hasNextPage;
}

class EditorialDetail {
  EditorialDetail.fromJson(Map<String, dynamic> json)
    : entry = EditorialEntry.fromJson(json),
      markdown = _text(json['content']?['markdown']),
      tags = (json['tags'] as List? ?? const [])
          .whereType<String>()
          .where((tag) => tag.trim().isNotEmpty)
          .toList(growable: false);

  final EditorialEntry entry;
  final String? markdown;
  final List<String> tags;
}

String? _text(Object? value) =>
    value is String && value.trim().isNotEmpty ? value.trim() : null;

Uri? editorialWebUri(String? value, {Uri? base}) {
  if (value == null || value.trim().isEmpty) return null;
  final parsed = Uri.tryParse(value.trim());
  if (parsed == null) return null;
  final uri = base?.resolveUri(parsed) ?? parsed;
  if (!uri.hasAuthority ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      (uri.scheme != 'https' && uri.scheme != 'http')) {
    return null;
  }
  return uri;
}
