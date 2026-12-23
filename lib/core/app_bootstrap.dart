import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:logging/logging.dart';
import 'package:thadam/core/constants/oauth_client_ids.dart';
import 'package:thadam/core/di/service_locator.dart';
import 'package:thadam/core/logging/logging_service.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/core/theme/app_theme.dart';
import 'package:thadam/core/theme/theme_controller.dart';

/// Initializes all services in the right order before the first frame.
class AppBootstrap {
  AppBootstrap._();

  static Future<void> run() async {
    WidgetsFlutterBinding.ensureInitialized();

    // Lock to portrait on phones; allow all orientations on tablets.
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);

    // Transparent status & navigation bars so the app bleeds edge-to-edge.
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
      ),
    );
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

    // Logging
    LoggingService.init(Level.INFO);
    await OAuthClientIds.init();
    final log = LoggingService.logger;

    // DI
    log.info('Bootstrap: registering services…');
    await setupServiceLocator();

    // Settings (must run before ThemeController reads them)
    log.info('Bootstrap: loading settings…');
    await SettingsManager().init();

    // Apply the initial system overlay based on persisted theme
    AppTheme.applySystemOverlay(ThemeController().current);

    log.info('Bootstrap: complete');
  }
}
