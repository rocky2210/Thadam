/// Reads a page returned by an explicit AniList adult-content filter.
List<Map<String, dynamic>> catalogPageMedia(
  Object? page, {
  required bool adult,
}) {
  final media = page is Map ? page['media'] as List? : null;
  return [
    for (final item in (media ?? const []).whereType<Map<String, dynamic>>())
      if (item['isAdult'] == adult)
        item
      else if (item['isAdult'] == null)
        {...item, 'isAdult': adult},
  ];
}

List<Map<String, dynamic>> mergeCatalogMedia(
  List<Map<String, dynamic>> regular,
  List<Map<String, dynamic>> adult,
  String sort,
) {
  if (regular.isEmpty) return adult;
  if (adult.isEmpty) return regular;
  final items = [...regular, ...adult];

  int number(Map item, String field) => item[field] as int? ?? 0;
  int startDate(Map<String, dynamic> item) {
    final date = item['startDate'];
    if (date is! Map || date['year'] is! int) return 0;
    return (date['year'] as int) * 10000 +
        number(date, 'month') * 100 +
        number(date, 'day');
  }

  items.sort((first, second) {
    final order = switch (sort) {
      'TITLE_ROMAJI' =>
        ((first['title']?['romaji'] as String?) ?? '').toLowerCase().compareTo(
          ((second['title']?['romaji'] as String?) ?? '').toLowerCase(),
        ),
      'START_DATE' => startDate(first).compareTo(startDate(second)),
      'START_DATE_DESC' => startDate(second).compareTo(startDate(first)),
      _ => _compareMetric(first, second, sort),
    };
    return order != 0
        ? order
        : number(first, 'id').compareTo(number(second, 'id'));
  });
  return items;
}

int _compareMetric(
  Map<String, dynamic> first,
  Map<String, dynamic> second,
  String sort,
) {
  final field = switch (sort) {
    'TRENDING_DESC' => 'trending',
    'SCORE_DESC' => 'averageScore',
    'FAVOURITES_DESC' => 'favourites',
    _ => 'popularity',
  };
  return (second[field] as int? ?? 0).compareTo(first[field] as int? ?? 0);
}
