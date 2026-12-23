import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Shows a short, non-blocking celebration over the current route.
void showThadamConfetti(
  BuildContext context, {
  Duration duration = const Duration(seconds: 3),
}) {
  if (MediaQuery.disableAnimationsOf(context)) return;
  final overlay = Overlay.of(context, rootOverlay: true);
  late final OverlayEntry entry;
  entry = OverlayEntry(builder: (_) => _ThadamConfetti(duration: duration));
  overlay.insert(entry);
  Future<void>.delayed(duration, entry.remove);
}

class _ThadamConfetti extends StatefulWidget {
  final Duration duration;

  const _ThadamConfetti({required this.duration});

  @override
  State<_ThadamConfetti> createState() => _ThadamConfettiState();
}

class _ThadamConfettiState extends State<_ThadamConfetti>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
  )..forward();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: SizedBox.expand(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) =>
              CustomPaint(painter: _ConfettiPainter(_controller.value)),
        ),
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  final double progress;

  const _ConfettiPainter(this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    const colors = [
      Color(0xFF22C99A),
      Color(0xFF72D7FF),
      Color(0xFFFFD166),
      Color(0xFFFF7A90),
      Color(0xFFF7F4E9),
    ];
    final paint = Paint();
    for (var i = 0; i < 52; i++) {
      final seed = i * 0.61803398875;
      final x = ((seed % 1) * size.width) + math.sin(progress * 10 + i) * 28;
      final startY = -20.0 - (i % 8) * 24;
      final y =
          startY + progress * (size.height + 180) * (0.62 + (i % 5) * .08);
      paint.color = colors[i % colors.length];
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(progress * (i.isEven ? 10 : -10) + i);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-4, -7, 8, 14),
          const Radius.circular(2),
        ),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
