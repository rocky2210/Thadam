import 'package:thadam/core/di/service_locator.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/features/profile/services/user_service.dart';
import 'package:thadam/features/profile/widgets/profile_user_tile.dart';
import 'package:thadam/features/profile/widgets/user_page_list.dart';
import 'package:flutter/material.dart';

class UserConnectionsScreen extends StatelessWidget {
  const UserConnectionsScreen({
    super.key,
    required this.userId,
    required this.initialTab,
  });

  final int userId;
  final UserConnections initialTab;

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    final service = getIt<UserService>();
    return DefaultTabController(
      initialIndex: initialTab.index,
      length: UserConnections.values.length,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Connections'),
          bottom: TabBar(
            labelColor: colors.accent,
            indicatorColor: colors.accent,
            tabs: [
              for (final tab in UserConnections.values) Tab(text: tab.label),
            ],
          ),
        ),
        body: SafeArea(
          top: false,
          child: TabBarView(
            children: [
              for (final tab in UserConnections.values)
                UserPageList<UserSummary>(
                  key: ValueKey(tab),
                  load: (page) => service.fetchConnections(userId, tab, page),
                  idOf: (user) => user.id,
                  emptyMessage: tab == UserConnections.following
                      ? 'No followed users.'
                      : 'No followers.',
                  errorMessage:
                      'Could not load ${tab.label.toLowerCase()}. Retry',
                  itemBuilder: (context, user) => ProfileUserTile(
                    id: user.id,
                    name: user.name,
                    avatar: user.avatar,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
