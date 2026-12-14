import 'dart:convert';

import 'package:thadam/features/list/models/media_list_models.dart';
import 'package:thadam/features/list/models/custom_list_options.dart';
import 'package:sqflite/sqflite.dart';

class MediaListStore {
  Database? _database;
  Future<Database>? _opening;
  final _revisions = <(int, String), int>{};

  int revision(int accountId, String type) =>
      _revisions[(accountId, type)] ?? 0;

  Future<Database> _db() async {
    final database = _database;
    if (database != null) return database;
    final opening = _opening ??= _open();
    try {
      return _database = await opening;
    } finally {
      if (identical(_opening, opening)) _opening = null;
    }
  }

  Future<Database> _open() async {
    final directory = await getDatabasesPath();
    return openDatabase(
      '$directory/thadam_my_list.db',
      version: 2,
      onUpgrade: (db, oldVersion, _) async {
        if (oldVersion < 2) {
          await db.execute(
            'ALTER TABLE list_snapshots ADD COLUMN refreshed_at INTEGER',
          );
        }
      },
      onCreate: (db, _) async {
        await db.execute('''
          CREATE TABLE list_snapshots (
            account_id INTEGER NOT NULL,
            media_type TEXT NOT NULL,
            refreshed_at INTEGER,
            PRIMARY KEY (account_id, media_type)
          )
        ''');
        await db.execute('''
          CREATE TABLE list_rows (
            account_id INTEGER NOT NULL,
            media_type TEXT NOT NULL,
            group_position INTEGER NOT NULL,
            entry_position INTEGER NOT NULL,
            entry_id INTEGER,
            payload TEXT NOT NULL,
            PRIMARY KEY (account_id, media_type, group_position, entry_position)
          )
        ''');
        await db.execute('''
          CREATE INDEX list_rows_entry
          ON list_rows (account_id, media_type, entry_id)
        ''');
      },
    );
  }

  Future<({MediaListCollection collection, DateTime? refreshedAt})?> read(
    int accountId,
    String type,
  ) async {
    try {
      final db = await _db();
      final rows = await db.rawQuery(
        '''
        SELECT s.refreshed_at, r.entry_position, r.payload
        FROM list_snapshots s
        LEFT JOIN list_rows r
          ON s.account_id = r.account_id AND s.media_type = r.media_type
        WHERE s.account_id = ? AND s.media_type = ?
        ORDER BY r.group_position, r.entry_position
      ''',
        [accountId, type],
      );
      if (rows.isEmpty) return null;

      final lists = <Map<String, dynamic>>[];
      List<Map<String, dynamic>>? entries;
      for (final row in rows) {
        final payload = row['payload'] as String?;
        if (payload == null) continue;
        final data = jsonDecode(payload) as Map<String, dynamic>;
        if (row['entry_position'] == -1) {
          entries = [];
          lists.add({...data, 'entries': entries});
        } else {
          entries?.add(data);
        }
      }
      final refreshedAt = rows.first['refreshed_at'] as int?;
      return (
        collection: MediaListCollection.fromJson({'lists': lists}),
        refreshedAt: refreshedAt == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(refreshedAt),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> save(
    int accountId,
    String type,
    Map<String, dynamic> snapshot, {
    required int revisionAtFetch,
    required DateTime refreshedAt,
  }) async {
    if (revision(accountId, type) != revisionAtFetch) return;
    try {
      final db = await _db();
      await db.transaction((txn) async {
        if (revision(accountId, type) != revisionAtFetch) return;
        final owners = {'account_id': accountId, 'media_type': type};
        final batch = txn.batch();
        batch.insert('list_snapshots', {
          ...owners,
          'refreshed_at': refreshedAt.millisecondsSinceEpoch,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
        batch.delete(
          'list_rows',
          where: 'account_id = ? AND media_type = ?',
          whereArgs: [accountId, type],
        );
        final lists = (snapshot['lists'] as List? ?? const [])
            .whereType<Map<String, dynamic>>();
        for (final (groupPosition, list) in lists.indexed) {
          final group = {...owners, 'group_position': groupPosition};
          batch.insert('list_rows', {
            ...group,
            'entry_position': -1,
            'payload': jsonEncode({
              'name': list['name'],
              'status': list['status'],
              'isCustomList': list['isCustomList'],
            }),
          });
          final entries = (list['entries'] as List? ?? const [])
              .whereType<Map<String, dynamic>>();
          for (final (position, entry) in entries.indexed) {
            batch.insert('list_rows', {
              ...group,
              'entry_position': position,
              'entry_id': entry['id'],
              'payload': jsonEncode(entry),
            });
          }
        }
        await batch.commit(noResult: true);
      });
    } catch (_) {
      // SQLite is optional for a successful AniList response.
    }
  }

  Future<void> applySavedEntry(
    int accountId,
    String type,
    int entryId,
    Map<String, dynamic>? saved,
  ) async {
    _revisions.update(
      (accountId, type),
      (revision) => revision + 1,
      ifAbsent: () => 1,
    );
    try {
      final db = await _db();
      const where = 'account_id = ? AND media_type = ? AND entry_id = ?';
      final keys = [accountId, type, entryId];
      if (saved == null) {
        await db.delete('list_rows', where: where, whereArgs: keys);
        return;
      }
      const fields = [
        'status',
        'score',
        'progress',
        'progressVolumes',
        'repeat',
        'private',
        'updatedAt',
        'completedAt',
      ];
      await db.transaction((txn) async {
        final rows = await txn.query(
          'list_rows',
          where: where,
          whereArgs: keys,
        );
        final batch = txn.batch();
        String? updatedPayload;
        for (final row in rows) {
          final entry =
              jsonDecode(row['payload'] as String) as Map<String, dynamic>;
          for (final field in fields) {
            if (saved.containsKey(field)) entry[field] = saved[field];
          }
          final payload = jsonEncode(entry);
          updatedPayload ??= payload;
          batch.update(
            'list_rows',
            {'payload': payload},
            where: '$where AND group_position = ? AND entry_position = ?',
            whereArgs: [...keys, row['group_position'], row['entry_position']],
          );
        }
        if (updatedPayload != null && saved['customLists'] is Map) {
          final memberships = enabledCustomLists(saved['customLists']);
          final groups = await txn.query(
            'list_rows',
            where: 'account_id = ? AND media_type = ? AND entry_position = -1',
            whereArgs: [accountId, type],
          );
          final existingGroups = rows
              .map((row) => row['group_position'])
              .toSet();
          for (final group in groups) {
            final payload =
                jsonDecode(group['payload'] as String) as Map<String, dynamic>;
            if (payload['isCustomList'] != true) continue;
            final position = group['group_position'];
            final selected = memberships.contains(payload['name']);
            if (!selected && existingGroups.contains(position)) {
              batch.delete(
                'list_rows',
                where: '$where AND group_position = ?',
                whereArgs: [...keys, position],
              );
            } else if (selected && !existingGroups.contains(position)) {
              final maxPosition = await txn.rawQuery(
                'SELECT MAX(entry_position) FROM list_rows WHERE account_id = ? AND media_type = ? AND group_position = ?',
                [accountId, type, position],
              );
              batch.insert('list_rows', {
                'account_id': accountId,
                'media_type': type,
                'group_position': position,
                'entry_position':
                    (Sqflite.firstIntValue(maxPosition) ?? -1) + 1,
                'entry_id': entryId,
                'payload': updatedPayload,
              });
            }
          }
        }
        await batch.commit(noResult: true);
      });
    } catch (_) {
      // The change was already accepted by AniList.
    }
  }
}
