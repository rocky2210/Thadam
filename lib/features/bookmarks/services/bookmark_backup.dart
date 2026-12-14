import 'dart:convert';

import '../models/bookmark.dart';

enum BookmarkBackupFormat { json, text }

class BookmarkBackup {
  static const _format = 'thadam-bookmarks';
  static const _textHeader = '# Thadam bookmarks';
  static final _aniListLink = RegExp(
    r'^https://anilist\.co/(anime|manga)/(\d+)(?:/[^?#]*)?(?:[?#].*)?$',
  );

  static String encode(List<Bookmark> bookmarks, BookmarkBackupFormat format) {
    if (format == BookmarkBackupFormat.json) {
      return const JsonEncoder.withIndent('  ').convert({
        'format': _format,
        'version': 1,
        'bookmarks': bookmarks.map((bookmark) => bookmark.toJson()).toList(),
      });
    }
    return [
      _textHeader,
      for (final bookmark in bookmarks)
        [
          'https://anilist.co/${bookmark.media.type!.toLowerCase()}/${bookmark.media.id}',
          _singleLine(bookmark.media.title),
          _singleLine(bookmark.media.coverImage),
          bookmark.media.isAdult?.toString() ?? '',
          _singleLine(bookmark.media.format ?? ''),
          '${bookmark.savedAt}',
        ].join('\t'),
    ].join('\n');
  }

  static List<Bookmark> decode(String input) {
    final contents = input.replaceFirst(RegExp(r'^\uFEFF'), '').trim();
    if (contents.isEmpty) {
      throw const FormatException('The bookmark file is empty.');
    }
    if (contents.startsWith('{')) {
      final data = jsonDecode(contents);
      if (data is! Map ||
          data['format'] != _format ||
          data['version'] != 1 ||
          data['bookmarks'] is! List) {
        throw const FormatException('Choose a Thadam bookmarks JSON file.');
      }
      return [
        for (final entry in data['bookmarks'] as List)
          if (entry is Map<String, dynamic>)
            Bookmark.fromJson(entry)
          else
            throw const FormatException('Invalid bookmark in JSON file.'),
      ];
    }
    final bookmarks = <Bookmark>[];
    var hasHeader = false;
    for (final line in const LineSplitter().convert(contents)) {
      final value = line.trim();
      if (value.isEmpty) continue;
      if (value == _textHeader) {
        hasHeader = true;
        continue;
      }
      final columns = line.split('\t');
      final match = _aniListLink.firstMatch(columns.first.trim());
      if (match == null) {
        throw const FormatException(
          'Use a Thadam bookmark file or one AniList title link per line.',
        );
      }
      String? field(int index) =>
          index < columns.length ? columns[index] : null;
      bookmarks.add(
        Bookmark.fromJson({
          'id': int.tryParse(match[2]!),
          'type': match[1]!.toUpperCase(),
          'title': field(1),
          'coverImage': field(2),
          'isAdult': switch (field(3)) {
            'true' => true,
            'false' => false,
            _ => null,
          },
          'format': field(4)?.isEmpty == false ? field(4) : null,
          'savedAt': int.tryParse(field(5) ?? ''),
        }),
      );
    }
    if (bookmarks.isEmpty && !hasHeader) {
      throw const FormatException('No anime or manga bookmarks were found.');
    }
    return bookmarks;
  }

  static String _singleLine(String input) =>
      input.replaceAll(RegExp(r'[\t\r\n]+'), ' ').trim();
}
