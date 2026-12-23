import 'package:flutter/material.dart';
import 'package:thadam/core/settings/settings_manager.dart';

/// Shared motion tokens for Thadam.
abstract final class AppMotion {
  static Duration duration(Duration normal) =>
      SettingsManager().minimalDesign ? Duration.zero : normal;

  static Future<void> backToTop(ScrollController controller) async {
    if (!controller.hasClients) return;
    if (SettingsManager().minimalDesign) {
      controller.jumpTo(0);
      return;
    }
    await controller.animateTo(
      0,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  /// Press feedback, hovers, colour swaps.
  static const Duration fast = Duration(milliseconds: 140);

  /// Default: entrances, expansions, state changes.
  static const Duration base = Duration(milliseconds: 260);

  /// Page transitions and larger surfaces (sheets, dialogs).
  static const Duration slow = Duration(milliseconds: 360);

  /// Standard decelerate — anything entering the screen.
  static const Curve enter = Curves.easeOutCubic;

  /// Emphasised in-out for things that move and settle.
  static const Curve emphasized = Curves.easeInOutCubic;

  /// A slight overshoot for press-release feedback.
  static const Curve overshoot = Curves.easeOutBack;

  /// Per-item delay in a staggered list.
  static const Duration stagger = Duration(milliseconds: 32);
  static const int staggerCap = 8;

  static Duration staggerDelay(int index) =>
      stagger * index.clamp(0, staggerCap);
}

/// Reads the active mode at tap time, including for tabs kept in an IndexedStack.
/// Direct swipes are still handled by TabBarView.
class ThadamTabController extends TabController {
  ThadamTabController({
    required super.vsync,
    required super.length,
    super.initialIndex,
  });

  @override
  Duration get animationDuration => AppMotion.duration(super.animationDuration);

  @override
  void animateTo(int value, {Duration? duration, Curve curve = Curves.ease}) {
    super.animateTo(
      value,
      duration: AppMotion.duration(duration ?? animationDuration),
      curve: curve,
    );
  }
}

// ─── Entrance widget ──────────────────────────────────────────────────────────

/// Fade-and-slide entrance, optionally staggered by [index].
class ThadamEntrance extends StatefulWidget {
  final Widget child;
  final int index;
  final Duration duration;
  final double offset;
  final Axis axis;

  const ThadamEntrance({
    super.key,
    required this.child,
    this.index = 0,
    this.duration = AppMotion.base,
    this.offset = 14,
    this.axis = Axis.vertical,
  });

  @override
  State<ThadamEntrance> createState() => _ThadamEntranceState();
}

class _ThadamEntranceState extends State<ThadamEntrance>
    with SingleTickerProviderStateMixin {
  late final Duration _delay = AppMotion.staggerDelay(widget.index);

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _delay + widget.duration,
  );

  late final Animation<double> _curved = CurvedAnimation(
    parent: _controller,
    curve: Interval(
      _delay.inMicroseconds /
          (_delay + widget.duration).inMicroseconds.clamp(1, 1 << 31),
      1.0,
      curve: AppMotion.enter,
    ),
  );

  @override
  void initState() {
    super.initState();
    if (SettingsManager().minimalDesign) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    return AnimatedBuilder(
      animation: _curved,
      builder: (context, child) => Opacity(
        opacity: _curved.value,
        child: Transform.translate(
          offset: widget.axis == Axis.horizontal
              ? Offset((1 - _curved.value) * widget.offset, 0)
              : Offset(0, (1 - _curved.value) * widget.offset),
          child: child,
        ),
      ),
      child: widget.child,
    );
  }
}

// ─── Tappable widget ─────────────────────────────────────────────────────────

/// Scale-down feedback for flat tappable surfaces.
class ThadamTappable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double pressedScale;

  const ThadamTappable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.pressedScale = 0.96,
  });

  @override
  State<ThadamTappable> createState() => _ThadamTappableState();
}

class _ThadamTappableState extends State<ThadamTappable> {
  bool _pressed = false;

  void _set(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null || widget.onLongPress != null;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: enabled ? (_) => _set(true) : null,
      onTapUp: enabled ? (_) => _set(false) : null,
      onTapCancel: enabled ? () => _set(false) : null,
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: MediaQuery.disableAnimationsOf(context)
          ? widget.child
          : AnimatedScale(
              scale: _pressed ? widget.pressedScale : 1.0,
              duration: AppMotion.fast,
              curve: AppMotion.emphasized,
              child: widget.child,
            ),
    );
  }
}
