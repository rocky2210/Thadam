import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:thadam/core/di/service_locator.dart';
import 'package:thadam/core/settings/settings_enums.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/core/theme/app_typography.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/features/auth/services/auth_service.dart';
import 'package:thadam/features/mangabaka/client.dart' show mangaBaka;
import 'package:thadam/features/myanimelist/client.dart' show malClient;
import 'package:thadam/features/simkl/client.dart' show simkl;

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  final _auth = getIt<AuthService>();
  final _settings = SettingsManager();
  late final _sessions = Listenable.merge([_auth, malClient, mangaBaka, simkl]);
  bool _choosing = false;
  bool _guest = false;
  bool _saving = false;
  bool _resumeRedirect = true;
  AppServiceProvider? _pending;
  String? _error;

  @override
  void initState() {
    super.initState();
    _sessions.addListener(_sessionChanged);
    // A browser redirect can restart the app while authorization is pending.
    _sessionChanged();
  }

  @override
  void dispose() {
    _sessions.removeListener(_sessionChanged);
    super.dispose();
  }

  void _sessionChanged() {
    if (_saving || (_pending == null && !_resumeRedirect)) return;
    final provider = _pending ?? _settings.activeProvider;
    final connected = switch (provider) {
      AppServiceProvider.anilist => _auth.isLoggedInFor(provider.name),
      AppServiceProvider.myanimelist => malClient.connected,
      AppServiceProvider.mangabaka => mangaBaka.connected,
      AppServiceProvider.simkl => simkl.connected,
    };
    if (connected) {
      _finish();
      return;
    }
    if (_pending == null) return;
    final message = switch (provider) {
      AppServiceProvider.anilist => null,
      AppServiceProvider.myanimelist => malClient.error,
      AppServiceProvider.mangabaka => mangaBaka.error,
      AppServiceProvider.simkl => simkl.error,
    };
    if (message != null) _reset(message);
  }

  Future<void> _finish() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await _settings.finishWelcome();
    } catch (_) {
      if (mounted) _reset('Could not save your choice. Please try again.');
    }
  }

  void _reset([String? message]) {
    setState(() {
      _pending = null;
      _saving = false;
      _error = message;
    });
  }

  Future<void> _choose(AppServiceProvider provider) async {
    if (_pending != null || _saving) return;
    setState(() {
      _resumeRedirect = false;
      _pending = provider;
      _error = null;
    });
    try {
      await _settings.setActiveProvider(provider);
      if (!mounted || _pending != provider || _saving) return;
      if (_guest) return _finish();
      switch (provider) {
        case AppServiceProvider.anilist:
          final result = await _auth.login();
          if (!mounted || _pending != provider || _saving) return;
          if (result is AuthFailure) {
            _reset(result.message);
          } else if (result is AuthNeedsCredentials) {
            _reset('AniList sign-in is unavailable in this build.');
          } else if (result is AuthCancelled) {
            _reset();
          }
        case AppServiceProvider.myanimelist:
          await malClient.signIn();
        case AppServiceProvider.mangabaka:
          await mangaBaka.signIn();
        case AppServiceProvider.simkl:
          await simkl.signIn();
      }
      if (mounted && _pending == provider) _sessionChanged();
    } catch (_) {
      if (mounted && _pending == provider && !_saving) {
        _reset(
          'Could not connect to ${provider.displayName}. Please try again.',
        );
      }
    }
  }

  void _back() {
    if (_saving) return;
    if (_pending != null) {
      if (_pending == AppServiceProvider.anilist) _auth.cancelLogin();
      _reset();
    } else {
      setState(() {
        _choosing = false;
        _guest = false;
        _error = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    return PopScope(
      canPop: !_choosing && !_saving,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && _choosing) _back();
      },
      child: Scaffold(
        backgroundColor: colors.background,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_choosing)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: BackButton(onPressed: _back),
                      )
                    else
                      Center(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(24),
                          child: Image.asset(
                            'assets/images/Thadam Tracker Logo.png',
                            width: 96,
                            height: 96,
                            excludeFromSemantics: true,
                          ),
                        ),
                      ),
                    const SizedBox(height: 24),
                    Text(
                      !_choosing
                          ? 'Welcome to Thadam'
                          : _guest
                          ? 'Browse as a guest'
                          : 'Connect a service',
                      textAlign: _choosing ? TextAlign.start : TextAlign.center,
                      style: AppTypography.display(
                        color: colors.text,
                        fontSize: 28,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      !_choosing
                          ? 'Discover anime, manga, movies and TV series. Keep track of what you watch and read.'
                          : _guest
                          ? 'Choose where to browse. You can sign in later in Settings → Accounts.'
                          : 'Choose a service to sign in and sync your library. You can switch services anytime.',
                      textAlign: _choosing ? TextAlign.start : TextAlign.center,
                      style: AppTypography.sans(
                        color: colors.textMuted,
                        fontSize: 15,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 32),
                    if (!_choosing)
                      FilledButton.icon(
                        onPressed: () => setState(() => _choosing = true),
                        icon: const Icon(LucideIcons.arrow_right),
                        iconAlignment: IconAlignment.end,
                        label: const Text('Next'),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 52),
                        ),
                      )
                    else ...[
                      for (final provider in AppServiceProvider.values)
                        _providerTile(provider),
                      if (_error != null)
                        Text(_error!, style: TextStyle(color: colors.error)),
                      if (_pending != null && !_saving && !_guest) ...[
                        Text(
                          'Finish signing in to ${_pending!.displayName} in your browser.',
                          style: TextStyle(color: colors.textMuted),
                        ),
                        TextButton(
                          onPressed: _back,
                          child: const Text('Choose another service'),
                        ),
                      ] else if (!_saving && _pending == null)
                        TextButton(
                          onPressed: () => setState(() {
                            _guest = !_guest;
                            _error = null;
                          }),
                          child: Text(
                            _guest ? 'Sign in instead' : 'Browse as a guest',
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _providerTile(AppServiceProvider provider) {
    final colors = context.thadamColors;
    final description = switch (provider) {
      AppServiceProvider.anilist ||
      AppServiceProvider.myanimelist => 'Anime and manga',
      AppServiceProvider.mangabaka => 'Manga, manhwa and novels',
      AppServiceProvider.simkl => 'Movies, TV series and anime',
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: colors.border),
          borderRadius: BorderRadius.circular(16),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          onTap: _pending == null && !_saving ? () => _choose(provider) : null,
          leading: Icon(provider.icon, color: colors.accent),
          title: Text(
            provider.displayName,
            style: AppTypography.display(color: colors.text, fontSize: 17),
          ),
          subtitle: Text(
            description,
            style: AppTypography.sans(color: colors.textMuted, fontSize: 13),
          ),
          trailing: _pending == provider
              ? const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Icon(LucideIcons.chevron_right, color: colors.textMuted),
        ),
      ),
    );
  }
}
