import 'package:thadam/features/home/models/home_models.dart';

enum ProfileFavoriteCategory {
  anime('Anime'),
  manga('Manga'),
  characters('Characters', entityKind: 'Character'),
  staff('Staff', entityKind: 'Staff'),
  studios('Studios', entityKind: 'Studio');

  const ProfileFavoriteCategory(this.label, {this.entityKind});

  final String label;
  final String? entityKind;
}

class ProfileFavorite {
  ProfileFavorite.fromJson(
    Map<String, dynamic> json,
    ProfileFavoriteCategory category,
  ) : id = json['id'] as int,
      media = category.entityKind == null ? MediaItem.fromJson(json) : null,
      name = category == ProfileFavoriteCategory.studios
          ? json['name'] as String?
          : (json['name'] as Map?)?['full'] as String?,
      image = (json['image'] as Map?)?['large'] as String?;

  final int id;
  final MediaItem? media;
  final String? name;
  final String? image;
}

class ProfileFavoritesPage {
  const ProfileFavoritesPage({this.items = const [], this.hasMore = false});

  factory ProfileFavoritesPage.fromJson(
    Map<String, dynamic>? json,
    ProfileFavoriteCategory category,
  ) {
    final nodes = json?['nodes'] as List? ?? const [];
    return ProfileFavoritesPage(
      items: [
        for (final node in nodes.whereType<Map<String, dynamic>>())
          if (node['id'] is int) ProfileFavorite.fromJson(node, category),
      ],
      hasMore: json?['pageInfo']?['hasNextPage'] == true,
    );
  }

  final List<ProfileFavorite> items;
  final bool hasMore;
}
