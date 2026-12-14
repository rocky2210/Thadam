import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/features/profile/screens/public_profile_screen.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

class ProfileUserTile extends StatelessWidget {
  const ProfileUserTile({
    super.key,
    required this.id,
    required this.name,
    this.avatar,
  });

  final int id;
  final String name;
  final String? avatar;

  @override
  Widget build(BuildContext context) {
    final image = avatar;
    return Card(
      color: context.thadamColors.surface,
      margin: EdgeInsets.zero,
      child: ListTile(
        leading: CircleAvatar(
          foregroundImage: image == null || image.isEmpty
              ? null
              : CachedNetworkImageProvider(image, maxWidth: 120),
          child: const Icon(LucideIcons.user, size: 18),
        ),
        title: Text(name),
        trailing: const Icon(LucideIcons.chevron_right, size: 18),
        onTap: () =>
            PublicProfileScreen.open(context, id, name: name, avatar: image),
      ),
    );
  }
}
