import 'dart:convert';

/// Represents an authenticated user account stored securely on device.
/// Stored AniList connection.
class StoredAccount {
  final int id;
  final String provider; // AniList account
  final String name;
  final String? avatarUrl;
  final String? bannerUrl;
  final String accessToken;
  final DateTime createdAt;

  const StoredAccount({
    required this.id,
    this.provider = 'anilist',
    required this.name,
    this.avatarUrl,
    this.bannerUrl,
    required this.accessToken,
    required this.createdAt,
  });

  String get providerDisplayName => switch (provider) {
    _ => 'AniList',
  };

  Map<String, dynamic> toJson() => {
    'id': id,
    'provider': provider,
    'name': name,
    'avatarUrl': avatarUrl,
    'bannerUrl': bannerUrl,
    'accessToken': accessToken,
    'createdAt': createdAt.toIso8601String(),
  };

  factory StoredAccount.fromJson(Map<String, dynamic> json) => StoredAccount(
    id: json['id'] as int? ?? (json['name'] ?? 'user').hashCode.abs(),
    provider: json['provider'] as String? ?? 'anilist',
    name: json['name'] as String? ?? 'User',
    avatarUrl: json['avatarUrl'] as String?,
    bannerUrl: json['bannerUrl'] as String?,
    accessToken: json['accessToken'] as String? ?? '',
    createdAt: json['createdAt'] != null
        ? DateTime.tryParse(json['createdAt'] as String) ?? DateTime.now()
        : DateTime.now(),
  );

  StoredAccount copyWith({
    int? id,
    String? provider,
    String? name,
    String? avatarUrl,
    String? bannerUrl,
    String? accessToken,
    DateTime? createdAt,
  }) {
    return StoredAccount(
      id: id ?? this.id,
      provider: provider ?? this.provider,
      name: name ?? this.name,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      bannerUrl: bannerUrl ?? this.bannerUrl,
      accessToken: accessToken ?? this.accessToken,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  static String encodeList(List<StoredAccount> accounts) {
    return jsonEncode(accounts.map((a) => a.toJson()).toList());
  }

  static List<StoredAccount> decodeList(String rawJson) {
    try {
      final list = jsonDecode(rawJson) as List<dynamic>;
      return list
          .map((item) => StoredAccount.fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }
}
