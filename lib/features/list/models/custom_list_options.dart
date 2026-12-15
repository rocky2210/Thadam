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
  final user = collection['user'];
  final options = user is Map ? user['mediaListOptions'] : null;
  final configuredNames = customListNames(
    options is Map ? options[optionsKey] : null,
  );
  final namesByLowercase = <String, List<String>>{};
  for (final name in configuredNames) {
    namesByLowercase.putIfAbsent(name.toLowerCase(), () => []).add(name);
  }

  final groups = (collection['lists'] as List? ?? const [])
      .whereType<Map<String, dynamic>>();
  final lists = <Map<String, dynamic>>[];
  final customListPositions = <String, int>{};
  for (final group in groups) {
    final name = group['name'];
    if (group['isCustomList'] != true || name is! String) {
      lists.add(group);
      continue;
    }

    // Only resolve a case mismatch when AniList declares a single match.
    final matches = namesByLowercase[name.toLowerCase()];
    final configuredName = matches?.length == 1 ? matches!.single : name;
    final position = customListPositions[configuredName];
    if (position == null) {
      customListPositions[configuredName] = lists.length;
      lists.add({...group, 'name': configuredName});
    } else {
      final existing = lists[position];
      lists[position] = {
        ...existing,
        'entries': [
          ...?existing['entries'] as List?,
          ...?group['entries'] as List?,
        ],
      };
    }
  }

  return {
    ...collection,
    'lists': [
      ...lists,
      for (final name in configuredNames)
        if (!customListPositions.containsKey(name))
          {'name': name, 'isCustomList': true, 'entries': <Object>[]},
    ],
  };
}
