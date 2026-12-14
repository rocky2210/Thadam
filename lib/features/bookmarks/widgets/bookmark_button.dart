import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:thadam/core/di/service_locator.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/widgets/thadam_snack_bar.dart';
import 'package:thadam/features/home/models/home_models.dart';

import '../services/bookmark_store.dart';

class BookmarkButton extends StatefulWidget {
  const BookmarkButton({super.key, required this.item});

  final MediaItem item;

  @override
  State<BookmarkButton> createState() => _BookmarkButtonState();
}

class _BookmarkButtonState extends State<BookmarkButton> {
  final _store = getIt<BookmarkStore>();
  late Future<bool> _saved = _store.contains(widget.item);
  bool _writing = false;

  @override
  void initState() {
    super.initState();
    _store.addListener(_reload);
  }

  @override
  void dispose() {
    _store.removeListener(_reload);
    super.dispose();
  }

  void _reload() => setState(() => _saved = _store.contains(widget.item));

  Future<void> _toggle() async {
    if (_writing) return;
    setState(() => _writing = true);
    try {
      final next = !await _store.contains(widget.item);
      await _store.setSaved(widget.item, next);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          ThadamSnackBar(
            content: Text(
              next ? 'Bookmarked on this device' : 'Bookmark removed',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          ThadamSnackBar(content: const Text('Could not update the bookmark.')),
        );
      }
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
    future: _saved,
    builder: (context, snapshot) {
      final active = snapshot.data == true;
      return IconButton(
        isSelected: active,
        tooltip: active ? 'Remove local bookmark' : 'Save local bookmark',
        onPressed: _writing || snapshot.connectionState != ConnectionState.done
            ? null
            : _toggle,
        icon: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: .5),
            shape: BoxShape.circle,
          ),
          child: Icon(
            active ? LucideIcons.bookmark_check : LucideIcons.bookmark,
            color: active ? context.thadamColors.accent : Colors.white,
            size: 17,
          ),
        ),
      );
    },
  );
}
