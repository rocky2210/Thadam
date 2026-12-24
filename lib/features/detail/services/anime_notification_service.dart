import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/core/settings/settings_enums.dart';
import 'package:thadam/features/list/models/media_list_models.dart';

class AnimeNotificationItem {
  final String id;
  final int mediaId;
  final String seriesTitle;
  final int episodeNumber;
  final String releaseType; // 'SUB' or 'DUB'
  final DateTime scheduledTime;
  final DateTime notifiedAt;
  final bool isRead;

  const AnimeNotificationItem({
    required this.id,
    required this.mediaId,
    required this.seriesTitle,
    required this.episodeNumber,
    required this.releaseType,
    required this.scheduledTime,
    required this.notifiedAt,
    this.isRead = false,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'mediaId': mediaId,
    'seriesTitle': seriesTitle,
    'episodeNumber': episodeNumber,
    'releaseType': releaseType,
    'scheduledTime': scheduledTime.toIso8601String(),
    'notifiedAt': notifiedAt.toIso8601String(),
    'isRead': isRead,
  };

  factory AnimeNotificationItem.fromJson(Map<String, dynamic> json) {
    return AnimeNotificationItem(
      id: json['id'] as String,
      mediaId: json['mediaId'] as int? ?? 0,
      seriesTitle: json['seriesTitle'] as String,
      episodeNumber: json['episodeNumber'] as int,
      releaseType: json['releaseType'] as String? ?? 'SUB',
      scheduledTime: DateTime.parse(json['scheduledTime'] as String),
      notifiedAt: DateTime.parse(json['notifiedAt'] as String),
      isRead: json['isRead'] as bool? ?? false,
    );
  }

  AnimeNotificationItem copyWith({bool? isRead}) => AnimeNotificationItem(
    id: id,
    mediaId: mediaId,
    seriesTitle: seriesTitle,
    episodeNumber: episodeNumber,
    releaseType: releaseType,
    scheduledTime: scheduledTime,
    notifiedAt: notifiedAt,
    isRead: isRead ?? this.isRead,
  );
}

class AnimeNotificationService {
  static final AnimeNotificationService _instance =
      AnimeNotificationService._internal();
  factory AnimeNotificationService() => _instance;
  AnimeNotificationService._internal();

  static const String _storageKey = 'thadam_anime_notifications';
  static const String _notifiedIdsKey = 'thadam_notified_episode_ids';

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  final ValueNotifier<List<AnimeNotificationItem>> notifications =
      ValueNotifier([]);
  final Set<String> _notifiedIds = {};
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    try {
      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwinInit = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );
      const linuxInit = LinuxInitializationSettings(defaultActionName: 'Open');
      const initSettings = InitializationSettings(
        android: androidInit,
        iOS: darwinInit,
        macOS: darwinInit,
        linux: linuxInit,
      );

      await _localNotifications.initialize(settings: initSettings);

      // Request permission on Android 13+ (TIRAMISU)
      final androidPlatform = _localNotifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await androidPlatform?.requestNotificationsPermission();

      final prefs = await SharedPreferences.getInstance();
      final savedList = prefs.getStringList(_storageKey) ?? [];
      final savedIds = prefs.getStringList(_notifiedIdsKey) ?? [];

      _notifiedIds.addAll(savedIds);
      notifications.value = savedList
          .map((str) {
            try {
              return AnimeNotificationItem.fromJson(
                jsonDecode(str) as Map<String, dynamic>,
              );
            } catch (_) {
              return null;
            }
          })
          .whereType<AnimeNotificationItem>()
          .toList();
    } catch (e) {
      debugPrint('Error initializing AnimeNotificationService: $e');
    }
  }

  /// Checks currently watching anime from the user's list and triggers push notifications.
  Future<void> checkUpcomingForWatchingAnime(
    List<MediaListEntry> entries,
  ) async {
    await init();

    // Only currently watching animes ('CURRENT' status and 'ANIME' type)
    final watchingAnime = entries
        .where(
          (entry) =>
              entry.type == 'ANIME' && entry.status.toUpperCase() == 'CURRENT',
        )
        .toList();

    if (watchingAnime.isEmpty) return;

    for (final entry in watchingAnime) {
      if (!SettingsManager().allowsMedia(entry.isAdult)) continue;
      final next = entry.nextAiringEpisode;
      if (next == null) continue;

      // Only notify if airing today within the next 15 minutes (<= 900 seconds)
      const maxAiringWindowSeconds = 15 * 60; // 15 minutes
      if (next.timeUntilAiring > maxAiringWindowSeconds ||
          next.timeUntilAiring < -300) {
        continue;
      }

      final airDt = DateTime.now().add(Duration(seconds: next.timeUntilAiring));
      final epNum = next.episode;

      // Check SUB notification
      final subId = '${entry.mediaId}_ep${epNum}_SUB';
      if (!_notifiedIds.contains(subId)) {
        _notifiedIds.add(subId);
        final item = AnimeNotificationItem(
          id: subId,
          mediaId: entry.mediaId,
          seriesTitle: entry.title,
          episodeNumber: epNum,
          releaseType: 'SUB',
          scheduledTime: airDt,
          notifiedAt: DateTime.now(),
        );
        notifications.value = [item, ...notifications.value];

        // Format airing time text (e.g. "Airing in 12 min" or "Airing now")
        final minutesLeft = (next.timeUntilAiring / 60).ceil();
        final airingMsg = minutesLeft <= 0
            ? 'Airing now'
            : 'Airing in $minutesLeft min';

        // Fire native mobile push notification
        await _showPushNotification(item, airingMsg);
      }
    }

    await _persist();
  }

  Future<void> _showPushNotification(
    AnimeNotificationItem item,
    String airingText,
  ) async {
    try {
      final sound = SettingsManager().notificationSound;
      final audible = sound != AppSound.off;
      // Android fixes the sound when a channel is first created.
      final androidDetails = AndroidNotificationDetails(
        'thadam_anime_airing_${sound.name}',
        'Anime Airing Alerts · ${audible ? sound.label : "Silent"}',
        playSound: audible,
        sound: audible ? RawResourceAndroidNotificationSound(sound.name) : null,
        channelDescription:
            'Notifications when new episodes of your watching anime are airing',
        importance: Importance.high,
        priority: Priority.high,
        icon: '@mipmap/ic_launcher',
      );
      final iosDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: audible,
      );
      final details = NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      );

      final notifId =
          (item.mediaId.hashCode ^ item.episodeNumber.hashCode).abs() %
          2147483647;
      await _localNotifications.show(
        id: notifId,
        title: '🎬 Airing Soon: ${item.seriesTitle}',
        body:
            'Episode ${item.episodeNumber} (${item.releaseType}) — $airingText!',
        notificationDetails: details,
      );
    } catch (e) {
      debugPrint('Failed to show push notification: $e');
    }
  }

  Future<void> markAsRead(String id) async {
    notifications.value = notifications.value.map((item) {
      if (item.id == id) return item.copyWith(isRead: true);
      return item;
    }).toList();
    await _persist();
  }

  Future<void> markAllAsRead() async {
    notifications.value = notifications.value
        .map((item) => item.copyWith(isRead: true))
        .toList();
    await _persist();
  }

  Future<void> clearAll() async {
    notifications.value = [];
    _notifiedIds.clear();
    await _persist();
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = notifications.value
          .map((n) => jsonEncode(n.toJson()))
          .toList();
      await prefs.setStringList(_storageKey, list);
      await prefs.setStringList(_notifiedIdsKey, _notifiedIds.toList());
    } catch (_) {}
  }
}
