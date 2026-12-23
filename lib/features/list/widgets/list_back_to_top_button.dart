import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:thadam/core/motion/app_motion.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/widgets/design/thadam_nav.dart';

class ListBackToTopButton extends StatelessWidget {
  const ListBackToTopButton({
    super.key,
    required this.visible,
    required this.onPressed,
    required this.heroTag,
  });

  final bool visible;
  final VoidCallback onPressed;
  final String heroTag;

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    return AnimatedSlide(
      duration: AppMotion.duration(AppMotion.fast),
      offset: visible ? Offset.zero : const Offset(0, 1.6),
      child: AnimatedOpacity(
        duration: AppMotion.duration(AppMotion.fast),
        opacity: visible ? 1 : 0,
        child: Padding(
          padding: EdgeInsets.only(
            bottom: context.bottomBarPadding > 20
                ? context.bottomBarPadding - 20
                : 12,
          ),
          child: FloatingActionButton.small(
            heroTag: heroTag,
            tooltip: 'Back to top',
            onPressed: visible ? onPressed : null,
            backgroundColor: colors.accent,
            foregroundColor: colors.surface,
            child: const Icon(LucideIcons.arrow_up, size: 26),
          ),
        ),
      ),
    );
  }
}

/// The results scroll inside the header. Driving the outer controller to zero
/// restores both the results and the collapsed search and filter controls.
class NestedBrowseResults extends StatelessWidget {
  const NestedBrowseResults({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final nested = context.findAncestorStateOfType<NestedScrollViewState>()!;
    final inner = nested.innerController;
    final outer = nested.outerController;
    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        Positioned(
          right: 16,
          bottom: 16,
          child: ListenableBuilder(
            listenable: inner,
            builder: (context, _) {
              final visible = inner.positions.any(
                (position) => position.hasPixels && position.pixels > 240,
              );
              return IgnorePointer(
                ignoring: !visible,
                child: ListBackToTopButton(
                  visible: visible,
                  onPressed: () => AppMotion.backToTop(outer),
                  heroTag: 'browse-top-${identityHashCode(inner)}',
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
