import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path_provider/path_provider.dart';

enum FeedCacheBucket {
  home(12),
  browse(60),
  calendar(24),
  editorial(64),
  publication(64);

  const FeedCacheBucket(this.maxEntries);

  final int maxEntries;
}

/// Stores disposable feed responses. Credentials are kept out of cache keys
/// and payloads. Callers include viewer and query preferences where applicable.
class FeedDiskCache {
  static const _retention = Duration(days: 7);
  static const _maxEntryBytes = 2 * 1024 * 1024;

  final _writes = <FeedCacheBucket, Future<void>>{};
  int _writeIndex = 0;
  Directory? _root;

  Future<Directory> _directory(FeedCacheBucket bucket) async {
    final root = _root ??= await getApplicationCacheDirectory();
    return Directory.fromUri(
      root.uri.resolve('thadam-feeds-v1/${bucket.name}/'),
    );
  }

  Future<T> load<T>({
    required FeedCacheBucket bucket,
    required String key,
    required Duration freshness,
    required Future<Map<String, dynamic>> Function() fetch,
    required T Function(Map<String, dynamic>) decode,
    int page = 1,
    bool refresh = false,
    bool replacePages = false,
    bool useStaleOnError = true,
    bool Function()? canStore,
    void Function(T)? onCached,
  }) async {
    final prefix = '${sha256.convert(utf8.encode(key))}-';
    final filename = '$prefix$page.json';
    final cached = await _read(bucket, filename, decode);
    if (cached != null &&
        !refresh &&
        DateTime.now().difference(cached.$1) < freshness) {
      return cached.$2;
    }
    if (cached != null) onCached?.call(cached.$2);

    try {
      final payload = await fetch();
      final result = decode(payload);
      await _store(
        bucket,
        filename,
        payload,
        replacePrefix: replacePages ? prefix : null,
        canStore: canStore,
      );
      return result;
    } catch (_) {
      if (cached != null && !refresh && useStaleOnError) return cached.$2;
      rethrow;
    }
  }

  Future<T?> readCached<T>({
    required FeedCacheBucket bucket,
    required String key,
    required T Function(Map<String, dynamic>) decode,
    int page = 1,
  }) async {
    final prefix = sha256.convert(utf8.encode(key));
    final cached = await _read(bucket, '$prefix-$page.json', decode);
    return cached?.$2;
  }

  Future<(DateTime, T)?> _read<T>(
    FeedCacheBucket bucket,
    String filename,
    T Function(Map<String, dynamic>) decode,
  ) async {
    try {
      await _writes[bucket];
      final directory = await _directory(bucket);
      final file = File.fromUri(directory.uri.resolve(filename));
      final stat = await file.stat();
      if (stat.type != FileSystemEntityType.file ||
          stat.size > _maxEntryBytes ||
          DateTime.now().difference(stat.modified) >= _retention) {
        return null;
      }
      final payload =
          jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      return (stat.modified, decode(payload));
    } catch (_) {
      return null;
    }
  }

  Future<void> _store(
    FeedCacheBucket bucket,
    String filename,
    Map<String, dynamic> payload, {
    String? replacePrefix,
    bool Function()? canStore,
  }) async {
    final previous = _writes[bucket];
    final write = _write(
      bucket,
      filename,
      payload,
      replacePrefix,
      canStore,
      previous,
    );
    _writes[bucket] = write;
    try {
      await write;
    } finally {
      if (identical(_writes[bucket], write)) _writes.remove(bucket);
    }
  }

  Future<void> _write(
    FeedCacheBucket bucket,
    String filename,
    Map<String, dynamic> payload,
    String? replacePrefix,
    bool Function()? canStore,
    Future<void>? previous,
  ) async {
    File? temporary;
    try {
      await previous;
      if (canStore?.call() == false) return;
      final bytes = utf8.encode(jsonEncode(payload));
      if (bytes.length > _maxEntryBytes) return;
      final directory = await (await _directory(
        bucket,
      )).create(recursive: true);
      final target = File.fromUri(directory.uri.resolve(filename));
      temporary = File('${target.path}.$pid.${_writeIndex++}.tmp');
      await temporary.writeAsBytes(bytes, flush: true);
      if (canStore?.call() == false) return;

      if (replacePrefix != null) {
        await for (final file in directory.list(followLinks: false)) {
          if (file is! File || file.path == target.path) continue;
          final name = file.uri.pathSegments.last;
          if (name.startsWith(replacePrefix) && name.endsWith('.json')) {
            await file.delete();
          }
        }
      }
      await temporary.rename(target.path);
      temporary = null;
      await _prune(directory, bucket.maxEntries);
    } catch (_) {
      // Disk storage is optional. A failure must never block an API response.
    } finally {
      if (temporary != null) {
        try {
          await temporary.delete();
        } catch (_) {}
      }
    }
  }

  Future<void> _prune(Directory directory, int limit) async {
    final retained = <(File, DateTime)>[];
    final now = DateTime.now();
    await for (final file in directory.list(followLinks: false)) {
      if (file is! File) continue;
      final modified = await file.lastModified();
      if (now.difference(modified) >= _retention) {
        await file.delete();
      } else if (file.path.endsWith('.json')) {
        retained.add((file, modified));
      }
    }
    retained.sort((a, b) => b.$2.compareTo(a.$2));
    for (final (file, _) in retained.skip(limit)) {
      await file.delete();
    }
  }
}
