import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:thadam/features/home/models/home_models.dart';

import '../models/bookmark.dart';

class BookmarkStore extends ChangeNotifier {
  Future<Database>? _opening;

  Future<Database> _database() async {
    final opening = _opening ??= _open();
    try {
      return await opening;
    } catch (_) {
      if (identical(_opening, opening)) _opening = null;
      rethrow;
    }
  }

  Future<Database> _open() async {
    final folder = await getDatabasesPath();
    return openDatabase(
      '$folder/thadam_bookmarks.db',
      version: 1,
      onCreate: (db, _) => db.execute('''
        CREATE TABLE bookmarks (
          media_type TEXT NOT NULL CHECK (media_type IN ('ANIME', 'MANGA')),
          media_id INTEGER NOT NULL,
          saved_at INTEGER NOT NULL,
          payload TEXT NOT NULL,
          PRIMARY KEY (media_type, media_id)
        )
      '''),
    );
  }

  Future<List<Bookmark>> readAll() async {
    final db = await _database();
    final rows = await db.query(
      'bookmarks',
      orderBy: 'saved_at DESC, media_id DESC',
    );
    return [
      for (final row in rows)
        Bookmark.fromJson(
          jsonDecode(row['payload'] as String) as Map<String, dynamic>,
        ),
    ];
  }

  Future<bool> contains(MediaItem item) async {
    final db = await _database();
    final rows = await db.query(
      'bookmarks',
      columns: ['media_id'],
      where: 'media_type = ? AND media_id = ?',
      whereArgs: [item.type, item.id],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<void> fillMissingAdultFlags(String type, Map<int, bool> flags) async {
    if (flags.isEmpty) return;
    final db = await _database();
    await db.transaction((txn) async {
      for (final entry in flags.entries) {
        const where = 'media_type = ? AND media_id = ?';
        final args = [type, entry.key];
        final rows = await txn.query(
          'bookmarks',
          columns: ['payload'],
          where: where,
          whereArgs: args,
        );
        if (rows.isEmpty) continue;
        final payload =
            jsonDecode(rows.single['payload'] as String)
                as Map<String, dynamic>;
        if (payload['isAdult'] is bool) continue;
        payload['isAdult'] = entry.value;
        await txn.update(
          'bookmarks',
          {'payload': jsonEncode(payload)},
          where: where,
          whereArgs: args,
        );
      }
    });
  }

  Future<void> setSaved(MediaItem item, bool saved) async {
    if (!Bookmark.supports(item)) {
      throw ArgumentError('Expected anime or manga.');
    }
    final db = await _database();
    if (saved) {
      await db.insert(
        'bookmarks',
        _row(
          Bookmark(media: item, savedAt: DateTime.now().millisecondsSinceEpoch),
        ),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    } else {
      await db.delete(
        'bookmarks',
        where: 'media_type = ? AND media_id = ?',
        whereArgs: [item.type, item.id],
      );
    }
    notifyListeners();
  }

  Future<int> merge(List<Bookmark> bookmarks) async {
    if (bookmarks.isEmpty) return 0;
    final db = await _database();
    final count = await db.transaction((txn) async {
      final before = Sqflite.firstIntValue(
        await txn.rawQuery('SELECT COUNT(*) FROM bookmarks'),
      )!;
      final batch = txn.batch();
      for (final bookmark in bookmarks) {
        batch.insert(
          'bookmarks',
          _row(bookmark),
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
      await batch.commit(noResult: true);
      final after = Sqflite.firstIntValue(
        await txn.rawQuery('SELECT COUNT(*) FROM bookmarks'),
      )!;
      return after - before;
    });
    if (count > 0) notifyListeners();
    return count;
  }

  Map<String, Object?> _row(Bookmark bookmark) => {
    'media_type': bookmark.media.type,
    'media_id': bookmark.media.id,
    'saved_at': bookmark.savedAt,
    'payload': jsonEncode(bookmark.toJson()),
  };
}
