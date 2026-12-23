import 'package:thadam/core/widgets/design/thadam_search_field.dart';
import 'package:thadam/core/di/service_locator.dart';
import 'package:thadam/core/settings/settings_enums.dart';
import 'package:thadam/features/myanimelist/services.dart';
import 'package:thadam/core/network/anilist_client.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/theme/app_typography.dart';
import 'package:thadam/features/streaming/models/streaming_service.dart';
import 'package:thadam/features/streaming/widgets/streaming_service_icon.dart';
import 'package:flutter/material.dart';
import 'package:thadam/features/settings/widgets/settings_tile.dart';

class MyServicesScreen extends StatefulWidget {
  const MyServicesScreen({super.key});

  @override
  State<MyServicesScreen> createState() => _MyServicesScreenState();
}

class _MyServicesScreenState extends State<MyServicesScreen> {
  final _settings = SettingsManager();
  late Future<List<StreamingService>> _catalog = _loadServices();
  String _search = '';

  Future<List<StreamingService>> _loadServices() async {
    if (_settings.activeProvider == AppServiceProvider.myanimelist) {
      return malServices;
    }
    final data = await getIt<AnilistClient>().query(r'''
      query StreamingServices {
        ExternalLinkSourceCollection(type: STREAMING, mediaType: ANIME) {
          site icon color type isDisabled
        }
      }
    ''');
    return StreamingService.fromLinks(
      data['ExternalLinkSourceCollection'],
    ).toList()..sort((a, b) => a.key.compareTo(b.key));
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    return Scaffold(
      appBar: AppBar(title: const Text('My Services')),
      body: ListenableBuilder(
        listenable: _settings,
        builder: (context, _) {
          final selected = _settings.streamingServices;
          return FutureBuilder<List<StreamingService>>(
            future: _catalog,
            builder: (context, snapshot) {
              final catalog = {
                for (final key in selected) key: StreamingService(name: key),
                for (final service
                    in snapshot.data ?? const <StreamingService>[])
                  service.key: service,
              };
              final visible =
                  catalog.values
                      .where((service) => service.key.contains(_search))
                      .toList()
                    ..sort((a, b) => a.key.compareTo(b.key));
              return CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Choose the streaming services you use. Matches appear on anime cards in Home and Browse.',
                          ),
                          if (_settings.activeProvider ==
                              AppServiceProvider.myanimelist)
                            const Text(
                              'Matches also appear in Calendar. Availability may vary by region.',
                            ),
                          const SizedBox(height: 10),
                          Text(
                            '${selected.length} selected',
                            style: AppTypography.sans(
                              color: colors.accent,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 16),
                          ThadamSearchField(
                            hint: 'Search services',
                            onChanged: (value) => setState(
                              () => _search = value.trim().toLowerCase(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (snapshot.connectionState == ConnectionState.waiting)
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16),
                        child: LinearProgressIndicator(),
                      ),
                    ),
                  if (snapshot.hasError)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Could not load the AniList service catalog.',
                            ),
                            TextButton(
                              onPressed: () =>
                                  setState(() => _catalog = _loadServices()),
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (visible.isEmpty && snapshot.hasData)
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('No matching services'),
                      ),
                    ),
                  for (final isSelected in [true, false])
                    if (visible.any(
                      (service) => selected.contains(service.key) == isSelected,
                    ))
                      SliverToBoxAdapter(
                        child: SettingsGroup(
                          title: isSelected
                              ? 'Selected services'
                              : 'Available services',
                          children: [
                            for (final service in visible)
                              if (selected.contains(service.key) == isSelected)
                                SettingsTile(
                                  leading: SizedBox.square(
                                    dimension: 38,
                                    child: Center(
                                      child: StreamingServiceIcon(
                                        service: service,
                                        size: 28,
                                      ),
                                    ),
                                  ),
                                  title: service.name,
                                  trailing: Switch(
                                    value: isSelected,
                                    onChanged: (value) =>
                                        _settings.setStreamingService(
                                          service.key,
                                          value,
                                        ),
                                  ),
                                  onTap: () => _settings.setStreamingService(
                                    service.key,
                                    !isSelected,
                                  ),
                                ),
                          ],
                        ),
                      ),
                  const SliverToBoxAdapter(child: SizedBox(height: 24)),
                ],
              );
            },
          );
        },
      ),
    );
  }
}
