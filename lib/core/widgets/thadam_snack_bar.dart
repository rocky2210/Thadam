import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

/// Consistent feedback with a readable icon and a subtle outline.
class ThadamSnackBar extends SnackBar {
  ThadamSnackBar({
    super.key,
    required Widget content,
    super.backgroundColor,
    super.duration,
    super.action,
  }) : super(
         behavior: SnackBarBehavior.floating,
         shape: RoundedRectangleBorder(
           borderRadius: BorderRadius.circular(14),
           side: const BorderSide(color: Color(0x55808080)),
         ),
         content: Row(
           children: [
             const Icon(LucideIcons.info, size: 18, color: Colors.white),
             const SizedBox(width: 10),
             Expanded(child: content),
           ],
         ),
       );
}
