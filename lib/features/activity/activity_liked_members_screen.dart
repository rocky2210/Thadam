import 'package:thadam/core/di/service_locator.dart';
import 'package:thadam/features/auth/services/auth_service.dart';
import 'package:thadam/features/profile/widgets/profile_user_tile.dart';
import 'package:thadam/features/profile/widgets/user_page_list.dart';
import 'package:flutter/material.dart';

import 'activity_service.dart';

class ActivityLikedMembersScreen extends StatelessWidget {
  ActivityLikedMembersScreen({
    super.key,
    required this.service,
    required this.id,
    required this.reply,
  }) : _viewerId = service.viewerId;

  final ActivityService service;
  final int id;
  final bool reply;
  final int? _viewerId;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Liked by')),
    body: SafeArea(
      top: false,
      child: ListenableBuilder(
        listenable: getIt<AuthService>(),
        builder: (context, _) {
          if (service.viewerId != _viewerId) {
            return const Center(child: Text('The active account changed.'));
          }
          return UserPageList<ActivityAuthor>(
            load: (page) async {
              final result = await service.fetchLikedMembers(
                id,
                page,
                reply: reply,
              );
              return (
                items: result.items.where((user) => user.id != null).toList(),
                hasMore: result.hasMore,
              );
            },
            idOf: (user) => user.id!,
            emptyMessage: 'No likes yet.',
            errorMessage: 'Could not load likes. Retry',
            itemBuilder: (context, user) => ProfileUserTile(
              id: user.id!,
              name: user.name,
              avatar: user.avatar,
            ),
          );
        },
      ),
    ),
  );
}
