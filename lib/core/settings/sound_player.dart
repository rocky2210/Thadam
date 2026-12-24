import 'package:flutter/services.dart';
import 'package:thadam/core/settings/settings_enums.dart';
import 'package:thadam/core/settings/settings_manager.dart';

abstract final class SoundPlayer {
  static const _channel = MethodChannel('dev.thadam.client/sounds');

  static void listProgress() {
    final sound = SettingsManager().listSound;
    if (sound != AppSound.off) play(sound);
  }

  // Off also stops an active preview.
  static Future<void> play(AppSound sound, {bool notification = false}) async {
    try {
      await _channel.invokeMethod<void>('play', {
        'sound': sound.name,
        'notification': notification,
      });
    } on PlatformException {
      // Optional feedback must never turn a successful save into an error.
    } on MissingPluginException {
      // Android is the only platform with bundled sound resources.
    }
  }
}
