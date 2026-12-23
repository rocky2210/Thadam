import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:thadam/core/widgets/thadam_snack_bar.dart';

Future<void> copyMediaTitle(BuildContext context, String title) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await Clipboard.setData(ClipboardData(text: title));
  } catch (_) {
    if (context.mounted) {
      messenger.showSnackBar(
        ThadamSnackBar(content: const Text('Could not copy title')),
      );
    }
    return;
  }
  if (context.mounted) {
    messenger.showSnackBar(ThadamSnackBar(content: const Text('Title copied')));
  }
}

Widget copyableMediaTitle(
  BuildContext context,
  String title, {
  TextStyle? style,
  int? maxLines,
}) {
  void copy() => copyMediaTitle(context, title);
  return Semantics(
    button: true,
    hint: 'Copy title',
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: copy,
      onLongPress: copy,
      child: Text(
        title,
        style: style,
        maxLines: maxLines,
        overflow: maxLines == null ? null : TextOverflow.ellipsis,
      ),
    ),
  );
}
