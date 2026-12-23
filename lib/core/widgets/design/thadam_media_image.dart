import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/core/theme/thadam_colors.dart';

class ThadamMediaImage extends CachedNetworkImage {
  ThadamMediaImage({
    super.key,
    required super.imageUrl,
    required this.isAdult,
    super.width,
    super.height,
    super.fit,
    super.memCacheWidth,
    Duration fadeInDuration = const Duration(milliseconds: 500),
    Duration fadeOutDuration = const Duration(milliseconds: 1000),
    super.placeholder,
    super.errorWidget,
  }) : super(
         fadeInDuration: SettingsManager().minimalDesign
             ? Duration.zero
             : fadeInDuration,
         fadeOutDuration: SettingsManager().minimalDesign
             ? Duration.zero
             : fadeOutDuration,
       );

  final bool? isAdult;

  @override
  Widget build(BuildContext context) =>
      ThadamMediaCover(isAdult: isAdult, child: super.build(context));
}

class ThadamMediaCover extends StatelessWidget {
  const ThadamMediaCover({
    super.key,
    required this.isAdult,
    required this.child,
  });

  final bool? isAdult;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (isAdult == false) return child;

    final settings = SettingsManager();
    return ListenableBuilder(
      listenable: settings,
      builder: (context, child) {
        if (!settings.allowsMedia(isAdult)) {
          return ColoredBox(color: context.thadamColors.surfaceRaised);
        }
        if (!settings.blurAdultContent) return child!;
        return ClipRect(
          child: ImageFiltered(
            imageFilter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}
