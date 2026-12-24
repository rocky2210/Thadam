import 'package:thadam/features/simkl/client.dart' show simkl;
import 'package:thadam/features/simkl/shell.dart';
import 'package:thadam/features/myanimelist/client.dart';
import 'package:thadam/features/myanimelist/shell.dart';
import 'package:flutter/material.dart';
import 'package:thadam/core/settings/settings_enums.dart';
import 'package:thadam/features/mangabaka/client.dart';
import 'package:thadam/features/mangabaka/shell.dart';
import 'package:flutter/services.dart';
import 'package:thadam/core/app_bootstrap.dart';
import 'package:thadam/core/constants/app_constants.dart';
import 'package:thadam/core/di/service_locator.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/core/theme/app_theme.dart';
import 'package:thadam/core/theme/palette/thadam_palette.dart';
import 'package:thadam/core/theme/theme_controller.dart';
import 'package:thadam/core/widgets/design/thadam_confetti.dart';
import 'package:thadam/features/auth/services/auth_service.dart';
import 'package:thadam/features/auth/welcome_screen.dart';
import 'package:thadam/features/navigation/screens/main_screen.dart';

Future<void> main() async {
  await AppBootstrap.run();
  await mangaBaka.init();
  await malClient.init();
  await simkl.init();
  await SettingsManager().prepareWelcome(
    hasAccount:
        getIt<AuthService>().accounts.isNotEmpty ||
        mangaBaka.connected ||
        malClient.connected ||
        simkl.connected,
  );
  runApp(const ThadamApp());
}

/// The app root owns the theme and authenticated shell.
class ThadamApp extends StatefulWidget {
  const ThadamApp({super.key});

  @override
  State<ThadamApp> createState() => _ThadamAppState();
}

class _ThadamAppState extends State<ThadamApp> {
  final ThemeController _themes = ThemeController();
  final Map<Brightness, (ThadamPalette, bool, ThemeData)> _cache = {};
  late bool _wasLoggedIn;
  int? _activeAccountId;
  int _shellRevision = 0;

  (String, String, bool)? _lastAppearance;

  ThemeData _themeFor(ThadamPalette palette, bool showTooltips) {
    final settings = SettingsManager();
    final appearance = (
      settings.displayFontFamily,
      settings.bodyFontFamily,
      settings.minimalDesign,
    );
    if (_lastAppearance != appearance) {
      _cache.clear();
      _lastAppearance = appearance;
    }
    final cached = _cache[palette.brightness];
    if (cached != null && cached.$1 == palette && cached.$2 == showTooltips) {
      return cached.$3;
    }
    final theme = AppTheme.build(
      palette,
      showTooltips: showTooltips,
      minimal: settings.minimalDesign,
    );
    _cache[palette.brightness] = (palette, showTooltips, theme);
    return theme;
  }

  ThadamPalette? _lastPalette;

  @override
  void initState() {
    super.initState();
    _themes.addListener(_onThemeChanged);
    _wasLoggedIn = getIt<AuthService>().isLoggedIn;
    _activeAccountId = getIt<AuthService>().currentAccount?.id;
    getIt<AuthService>().addListener(_onAuthChanged);
    _lastPalette = _themes.current;
    AppTheme.applySystemOverlay(_themes.current);
  }

  @override
  void dispose() {
    _themes.removeListener(_onThemeChanged);
    getIt<AuthService>().removeListener(_onAuthChanged);
    super.dispose();
  }

  void _onAuthChanged() {
    final auth = getIt<AuthService>();
    final loggedIn = auth.isLoggedIn;
    final accountId = auth.currentAccount?.id;
    final changed = loggedIn != _wasLoggedIn || accountId != _activeAccountId;
    if (changed) {
      setState(() => _shellRevision++);
      if (loggedIn && !_wasLoggedIn) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final context = AppConstants.navigatorKey.currentContext;
          if (context != null) showThadamConfetti(context);
        });
      } else if (!loggedIn) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          AppConstants.navigatorKey.currentState?.popUntil(
            (route) => route.isFirst,
          );
        });
      }
    }
    _wasLoggedIn = loggedIn;
    _activeAccountId = accountId;
  }

  void _onThemeChanged() {
    final palette = _themes.current;
    if (palette == _lastPalette) return;
    _lastPalette = palette;
    AppTheme.applySystemOverlay(palette);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        SettingsManager(),
        _themes,
        getIt<AuthService>(),
      ]),
      builder: (context, _) {
        final settings = SettingsManager();

        return MaterialApp(
          navigatorKey: AppConstants.navigatorKey,
          title: AppConstants.appName,
          debugShowCheckedModeBanner: false,
          theme: _themeFor(_themes.lightPalette, settings.showTooltips),
          darkTheme: _themeFor(_themes.darkPalette, settings.showTooltips),
          themeMode: _themes.materialThemeMode,
          themeAnimationDuration: settings.minimalDesign
              ? Duration.zero
              : kThemeAnimationDuration,
          builder: (context, child) {
            final media = MediaQuery.of(context);
            return MediaQuery(
              data: media.copyWith(
                disableAnimations:
                    settings.minimalDesign || media.disableAnimations,
              ),
              child: child!,
            );
          },
          home: AnnotatedRegion<SystemUiOverlayStyle>(
            value: AppTheme.overlayFor(_themes.current),
            child: settings.showWelcome
                ? const WelcomeScreen()
                : settings.activeProvider == AppServiceProvider.simkl
                ? const SimklShell()
                : settings.activeProvider == AppServiceProvider.myanimelist
                ? const MyAnimeListShell()
                : settings.activeProvider == AppServiceProvider.mangabaka
                ? const MangaBakaShell()
                : MainScreen(key: ValueKey('account-shell-$_shellRevision')),
          ),
        );
      },
    );
  }
}
