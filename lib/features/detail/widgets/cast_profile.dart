import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/widgets/design/thadam_spinner.dart';
import 'package:url_launcher/url_launcher.dart';

class CastBio {
  const CastBio({
    this.image,
    this.description,
    this.facts = const [],
    this.works = const {},
  });

  final String? image, description;
  final List<String> facts;
  final Set<String> works;
}

class CastProfile {
  const CastProfile({
    required this.name,
    required this.role,
    required this.image,
    required this.source,
    this.url,
    this.load,
  });

  final String name, role, image, source;
  final String? url;
  final Future<CastBio> Function()? load;

  Future<void> open(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    sheetAnimationStyle: context.thadamAnimationStyle,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _CastSheet(this),
  );
}

class _CastSheet extends StatefulWidget {
  const _CastSheet(this.profile);
  final CastProfile profile;

  @override
  State<_CastSheet> createState() => _CastSheetState();
}

class _CastSheetState extends State<_CastSheet> {
  late Future<CastBio>? _details = widget.profile.load?.call();

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    final text = Theme.of(context).textTheme;
    final person = widget.profile;
    final link = Uri.tryParse(person.url ?? '');
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * .82,
      child: FutureBuilder<CastBio>(
        future: _details,
        builder: (context, snapshot) {
          final bio = snapshot.data;
          final image = bio?.image?.isNotEmpty == true
              ? bio!.image!
              : person.image;
          final description = (bio?.description ?? '')
              .replaceAll(RegExp(r'~![\s\S]*?!~'), '[Spoiler hidden]')
              .replaceAll(RegExp(r'<[^>]*>'), '')
              .trim();
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(LucideIcons.x),
                ),
              ),
              if (image.isNotEmpty)
                Center(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: CachedNetworkImage(
                      imageUrl: image,
                      width: 112,
                      height: 144,
                      fit: BoxFit.cover,
                      errorWidget: (_, _, _) => const Icon(LucideIcons.user),
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              Text(person.name, style: text.titleLarge),
              if (person.role.isNotEmpty)
                Text(person.role, style: TextStyle(color: colors.accent)),
              const SizedBox(height: 12),
              if (snapshot.connectionState == ConnectionState.waiting)
                const Center(child: ThadamSpinner())
              else if (snapshot.hasError)
                TextButton.icon(
                  icon: const Icon(LucideIcons.refresh_cw),
                  label: const Text('Retry details'),
                  onPressed: () => setState(() => _details = person.load!()),
                )
              else ...[
                if (bio != null && bio.facts.isNotEmpty) ...[
                  Text(bio.facts.join(' · ')),
                  const SizedBox(height: 16),
                ],
                SelectableText(
                  description.isEmpty ? 'No biography available.' : description,
                  style: TextStyle(color: colors.textMuted, height: 1.5),
                ),
                if (bio != null && bio.works.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  Text('Known for', style: text.titleMedium),
                  for (final title in bio.works.take(12))
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(title),
                    ),
                ],
              ],
              if (link != null &&
                  link.scheme == 'https' &&
                  link.host.isNotEmpty)
                TextButton.icon(
                  icon: const Icon(LucideIcons.external_link, size: 16),
                  label: Text('Open ${person.source}'),
                  onPressed: () =>
                      launchUrl(link, mode: LaunchMode.externalApplication),
                ),
            ],
          );
        },
      ),
    );
  }
}
