import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:thadam/core/di/service_locator.dart';
import 'package:thadam/core/widgets/thadam_snack_bar.dart';
import 'package:thadam/features/settings/widgets/settings_tile.dart';

import '../services/bookmark_backup.dart';
import '../services/bookmark_store.dart';

class BookmarkBackupScreen extends StatefulWidget {
  const BookmarkBackupScreen({super.key});

  @override
  State<BookmarkBackupScreen> createState() => _BookmarkBackupScreenState();
}

class _BookmarkBackupScreenState extends State<BookmarkBackupScreen> {
  static const _files = MethodChannel('dev.thadam.client/bookmark_files');

  final _store = getIt<BookmarkStore>();
  bool _busy = false;

  Future<void> _run(Future<String?> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final message = await action();
      if (mounted && message != null) _show(message);
    } on FormatException catch (error) {
      if (mounted) _show(error.message);
    } on PlatformException catch (error) {
      if (mounted) {
        _show(error.message ?? 'Could not access the bookmark file.');
      }
    } catch (_) {
      if (mounted) _show('Could not complete the bookmark file operation.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _export(BookmarkBackupFormat format) => _run(() async {
    final bookmarks = await _store.readAll();
    final contents = BookmarkBackup.encode(bookmarks, format);
    final saved = await _files.invokeMethod<bool>('write', {
      'bytes': Uint8List.fromList(utf8.encode(contents)),
      'json': format == BookmarkBackupFormat.json,
    });
    return saved == true ? 'Exported ${bookmarks.length} bookmarks.' : null;
  });

  Future<void> _import() => _run(() async {
    final bytes = await _files.invokeMethod<Uint8List>('read');
    if (bytes == null) return null;
    final bookmarks = BookmarkBackup.decode(utf8.decode(bytes));
    final added = await _store.merge(bookmarks);
    return added == 0
        ? 'No new bookmarks to import.'
        : 'Imported $added bookmarks.';
  });

  void _show(String message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(ThadamSnackBar(content: Text(message)));

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Bookmark backup')),
    body: ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        if (_busy) const LinearProgressIndicator(),
        SettingsGroup(
          title: 'Export bookmarks',
          children: [
            SettingsTile(
              icon: LucideIcons.code,
              title: 'Export as JSON',
              onTap: _busy ? null : () => _export(BookmarkBackupFormat.json),
            ),
            SettingsTile(
              icon: LucideIcons.file_text,
              title: 'Export as text',
              onTap: _busy ? null : () => _export(BookmarkBackupFormat.text),
            ),
          ],
        ),
        SettingsGroup(
          title: 'Import bookmarks',
          children: [
            SettingsTile(
              icon: LucideIcons.upload,
              title: 'Import a file',
              subtitle: 'Choose a JSON or text file to add bookmarks.',
              onTap: _busy ? null : _import,
            ),
          ],
        ),
      ],
    ),
  );
}
