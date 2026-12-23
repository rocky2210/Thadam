import 'dart:async';
import 'package:flutter/material.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/theme/app_typography.dart';
import 'package:thadam/core/motion/app_motion.dart';
import 'package:thadam/core/constants/app_constants.dart';
import 'package:thadam/core/widgets/design/thadam_media_image.dart';
import 'package:thadam/features/streaming/widgets/streaming_service_badges.dart';
import 'package:thadam/features/home/models/home_models.dart';

class _SpotlightHero extends StatelessWidget {
  final MediaItem item;
  final VoidCallback onTap;
  const _SpotlightHero({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;

    if (colors.minimal) {
      final metadata = [
        if (item.format != null) item.format!.replaceAll('_', ' '),
        if (item.type != 'MANGA' && (item.episodes ?? 0) > 0)
          '${item.episodes} episodes',
        if ((item.chapters ?? 0) > 0) '${item.chapters} chapters',
        if ((item.averageScore ?? 0) > 0)
          '★ ${(item.averageScore! / 10).toStringAsFixed(1)}',
      ];
      return ThadamTappable(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: ThadamMediaImage(
                    isAdult: item.isAdult,
                    imageUrl: item.bannerImage ?? item.coverImage,
                    fit: BoxFit.cover,
                    fadeInDuration: Duration.zero,
                    fadeOutDuration: Duration.zero,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                item.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.display(color: colors.text, fontSize: 20),
              ),
              if (metadata.isNotEmpty)
                Text(
                  metadata.join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.sans(
                    color: colors.textMuted,
                    fontSize: 13,
                  ),
                ),
            ],
          ),
        ),
      );
    }
    return ThadamTappable(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        height: 190,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppConstants.cardRadius),
          color: colors.surfaceRaised,
          boxShadow: [
            BoxShadow(
              color: colors.shadow,
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ThadamMediaImage(
              isAdult: item.isAdult,
              imageUrl: item.bannerImage ?? item.coverImage,
              fit: BoxFit.cover,
            ),
            // Gradient scrim
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.85),
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
            if (item.streamingServices.isNotEmpty)
              Positioned(
                top: 12,
                right: 12,
                child: StreamingServiceBadges(services: item.streamingServices),
              ),
            Positioned(
              bottom: 16,
              left: 16,
              right: 16,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: ThadamMediaImage(
                      isAdult: item.isAdult,
                      imageUrl: item.coverImage,
                      width: 55,
                      height: 78,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: colors.accent,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'FEATURED',
                            style: AppTypography.monoLabel(
                              color: colors.onAccent,
                              fontSize: 9,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          item.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.sans(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class FeaturedCarousel extends StatefulWidget {
  final List<MediaItem> items;
  final ValueChanged<MediaItem> onTap;
  const FeaturedCarousel({super.key, required this.items, required this.onTap});
  @override
  State<FeaturedCarousel> createState() => _FeaturedCarouselState();
}

class _FeaturedCarouselState extends State<FeaturedCarousel>
    with WidgetsBindingObserver {
  final _controller = PageController();
  Timer? _timer;
  int _index = 0;
  bool _resumed = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted ||
          MediaQuery.disableAnimationsOf(context) ||
          !_resumed ||
          widget.items.length < 2 ||
          !_controller.hasClients ||
          !TickerMode.of(context) ||
          ModalRoute.of(context)?.isCurrent == false ||
          _controller.position.isScrollingNotifier.value) {
        return;
      }
      _controller.animateToPage(
        (_index + 1) % widget.items.length,
        duration: const Duration(milliseconds: 550),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _resumed = state == AppLifecycleState.resumed;
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      SizedBox(
        height: context.thadamColors.minimal
            ? 148 + MediaQuery.textScalerOf(context).scale(46)
            : 220,
        child: PageView.builder(
          controller: _controller,
          itemCount: widget.items.length,
          onPageChanged: (index) => setState(() => _index = index),
          itemBuilder: (_, index) => _SpotlightHero(
            item: widget.items[index],
            onTap: () => widget.onTap(widget.items[index]),
          ),
        ),
      ),
      if (widget.items.length > 1)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < widget.items.length; i++)
                AnimatedContainer(
                  duration: context.thadamColors.minimal
                      ? Duration.zero
                      : const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == _index ? 16 : 5,
                  height: 5,
                  decoration: BoxDecoration(
                    color: i == _index
                        ? context.thadamColors.accent
                        : context.thadamColors.border,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
            ],
          ),
        ),
    ],
  );
}
