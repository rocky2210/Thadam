import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/features/streaming/models/streaming_service.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

class StreamingServiceIcon extends StatelessWidget {
  const StreamingServiceIcon({
    super.key,
    required this.service,
    required this.size,
  });

  final StreamingService service;
  final double size;

  @override
  Widget build(BuildContext context) {
    final hex = service.colorHex?.replaceFirst('#', '');
    final rgb = hex?.length == 6 ? int.tryParse(hex!, radix: 16) : null;
    final background = rgb == null
        ? context.thadamColors.surfaceRaised
        : Color(0xFF000000 | rgb);
    final fallback = service.initials == null
        ? Icon(
            LucideIcons.play,
            size: size * .58,
            color: background.computeLuminance() > .4
                ? Colors.black
                : Colors.white,
          )
        : FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              service.initials!,
              style: TextStyle(
                color: background.computeLuminance() > .4
                    ? Colors.black
                    : Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: size * .61,
              ),
            ),
          );
    final url = Uri.tryParse(service.iconUrl ?? '');
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      padding: EdgeInsets.all(size * .13),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(size * .22),
      ),
      child: url?.scheme == 'https'
          ? CachedNetworkImage(
              imageUrl: url.toString(),
              fit: BoxFit.contain,
              placeholder: (_, _) => fallback,
              errorWidget: (_, _, _) => fallback,
            )
          : fallback,
    );
  }
}
