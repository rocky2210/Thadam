import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/features/streaming/models/streaming_service.dart';
import 'package:thadam/features/streaming/widgets/streaming_service_icon.dart';
import 'package:flutter/material.dart';

class StreamingServiceBadges extends StatelessWidget {
  const StreamingServiceBadges({super.key, required this.services});

  final List<StreamingService> services;

  @override
  Widget build(BuildContext context) {
    if (services.isEmpty) return const SizedBox.shrink();
    final settings = SettingsManager();
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final selected = settings.streamingServices;
        final matches = services
            .where((service) => selected.contains(service.key))
            .toList();
        if (matches.isEmpty) return const SizedBox.shrink();

        return Tooltip(
          message: matches.map((service) => service.name).join(', '),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0xC0000000),
              borderRadius: BorderRadius.circular(7),
            ),
            child: Padding(
              padding: const EdgeInsets.all(3),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  StreamingServiceIcon(service: matches.first, size: 17),
                  if (matches.length > 1)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Text(
                        '+${matches.length - 1}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
