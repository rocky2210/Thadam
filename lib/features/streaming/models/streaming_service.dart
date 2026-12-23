class StreamingService {
  const StreamingService({
    required this.name,
    this.iconUrl,
    this.colorHex,
    this.initials,
  });

  final String name;
  final String? initials;
  final String? iconUrl;
  final String? colorHex;

  String get key => name.trim().toLowerCase();

  static List<StreamingService> fromLinks(Object? raw) {
    if (raw is! List) return const [];
    final services = <String, StreamingService>{};
    for (final link in raw.whereType<Map<String, dynamic>>()) {
      final name = link['site'] as String?;
      if (link['type'] != 'STREAMING' ||
          link['isDisabled'] == true ||
          name == null ||
          name.trim().isEmpty) {
        continue;
      }
      final service = StreamingService(
        name: name.trim(),
        iconUrl: link['icon'] as String?,
        colorHex: link['color'] as String?,
      );
      final previous = services[service.key];
      if (previous == null || previous.iconUrl == null) {
        services[service.key] = service;
      }
    }
    return services.values.toList(growable: false);
  }
}
