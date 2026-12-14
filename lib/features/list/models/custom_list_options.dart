List<String> customListNames(Object? options) {
  final names = options is Map ? options['customLists'] : null;
  return names is List
      ? names
            .whereType<String>()
            .where((name) => name.isNotEmpty)
            .toSet()
            .toList()
      : const [];
}

Set<String> enabledCustomLists(Object? memberships) => memberships is Map
    ? {
        for (final entry in memberships.entries)
          if (entry.key is String && entry.value == true) entry.key as String,
      }
    : {};

/// AniList may omit empty lists from the grouped entries response.
Map<String, dynamic> includeEmptyCustomLists(
  Map<String, dynamic> data,
  String optionsKey,
) {
  final collection = data['MediaListCollection'] as Map<String, dynamic>;
  final lists = (collection['lists'] as List? ?? const [])
      .whereType<Map<String, dynamic>>()
      .toList();
  final present = {
    for (final group in lists)
      if (group['isCustomList'] == true) group['name'],
  };
  final user = collection['user'];
  final options = user is Map ? user['mediaListOptions'] : null;
  return {
    ...collection,
    'lists': [
      ...lists,
      for (final name in customListNames(
        options is Map ? options[optionsKey] : null,
      ))
        if (!present.contains(name))
          {'name': name, 'isCustomList': true, 'entries': <Object>[]},
    ],
  };
}
