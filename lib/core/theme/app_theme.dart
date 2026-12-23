import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:thadam/core/constants/app_constants.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/theme/app_typography.dart';
import 'package:thadam/core/theme/palette/thadam_palette.dart';

/// Builds ThemeData from an ThadamPalette.
class AppTheme {
  AppTheme._();

  static SystemUiOverlayStyle overlayFor(ThadamPalette p) {
    final icons = p.isDark ? Brightness.light : Brightness.dark;
    return SystemUiOverlayStyle(
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarContrastEnforced: false,
      systemNavigationBarIconBrightness: icons,
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: icons,
      statusBarBrightness: p.brightness,
    );
  }

  static void applySystemOverlay(ThadamPalette p) =>
      SystemChrome.setSystemUIOverlayStyle(overlayFor(p));

  static ThemeData build(
    ThadamPalette p, {
    required bool showTooltips,
    bool minimal = false,
  }) {
    final base = p.isDark
        ? ThemeData.dark(useMaterial3: true)
        : ThemeData.light(useMaterial3: true);
    final typography = Typography.material2021(
      platform: TargetPlatform.android,
    );
    final textBase = (p.isDark ? typography.white : typography.black).apply(
      bodyColor: p.text,
      displayColor: p.text,
    );

    return base.copyWith(
      extensions: [ThadamColors(p, minimal: minimal)],
      splashFactory: minimal ? NoSplash.splashFactory : base.splashFactory,
      highlightColor: minimal ? Colors.transparent : base.highlightColor,
      // Flutter merges the script-specific sizes with the color theme at lookup.
      typography: typography.copyWith(
        englishLike: typography.englishLike.apply(fontSizeFactor: .96),
        dense: typography.dense.apply(fontSizeFactor: .96),
        tall: typography.tall.apply(fontSizeFactor: .96),
      ),
      textTheme: AppTypography.textTheme(textBase),
      colorScheme: ColorScheme.fromSeed(
        seedColor: p.accent,
        brightness: p.brightness,
        surface: p.background,
        onSurface: p.text,
        onSurfaceVariant: p.textMuted,
        surfaceContainerLowest: p.background,
        surfaceContainerLow: p.surface,
        surfaceContainer: p.surface,
        surfaceContainerHigh: p.surfaceRaised,
        surfaceContainerHighest: p.surfaceRaised,
        primary: p.accent,
        onPrimary: p.onAccent,
        secondary: p.accent,
        onSecondary: p.onAccent,
        outline: p.border,
        outlineVariant: p.border,
        error: p.error,
        shadow: p.shadow,
        scrim: p.scrim,
      ),
      scaffoldBackgroundColor: p.background,
      canvasColor: p.background,
      cardColor: p.surface,
      iconTheme: IconThemeData(color: p.text, size: 20),
      dividerColor: Colors.transparent,
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: p.accent,
        selectionColor: p.accent.withValues(alpha: 0.35),
        selectionHandleColor: p.accent,
      ),
      tooltipTheme: _tooltip(p, showTooltips),
      dialogTheme: _dialog(p),
      bottomSheetTheme: _bottomSheet(p),
      appBarTheme: minimal
          ? _appBar(
              p,
              minimal,
            ).copyWith(backgroundColor: p.surface, elevation: 0)
          : _appBar(p, minimal),
      inputDecorationTheme: minimal
          ? _inputDecoration(p).copyWith(
              fillColor: p.background,
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: p.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: p.accent, width: 1.5),
              ),
            )
          : _inputDecoration(p),
      chipTheme: _chip(p),
      cardTheme: _card(p),
      textButtonTheme: _textButton(p),
      filledButtonTheme: minimal
          ? FilledButtonThemeData(
              style: FilledButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6),
                ),
                animationDuration: Duration.zero,
              ),
            )
          : base.filledButtonTheme,
      elevatedButtonTheme: _elevatedButton(p),
      floatingActionButtonTheme: _floatingActionButton(p),
      outlinedButtonTheme: _outlinedButton(p),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: p.text, iconSize: 20),
      ),
      switchTheme: _switch(p),
      checkboxTheme: _checkbox(p),
      radioTheme: _radio(p),
      sliderTheme: _slider(p),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: p.accent,
        linearTrackColor: p.surfaceRaised,
        circularTrackColor: Colors.transparent,
      ),
      tabBarTheme: _tabBar(p),
      snackBarTheme: _snackBar(p),
      popupMenuTheme: _popupMenu(p),
      listTileTheme: _listTile(p),
      pageTransitionsTheme: minimal
          ? PageTransitionsTheme(
              builders: {
                for (final platform in TargetPlatform.values)
                  platform: const _InstantTransitions(),
              },
            )
          : _pageTransitions,
    );
  }

  static TooltipThemeData _tooltip(ThadamPalette p, bool showTooltips) =>
      TooltipThemeData(
        triggerMode: showTooltips ? null : TooltipTriggerMode.manual,
        waitDuration: showTooltips
            ? const Duration(milliseconds: 350)
            : const Duration(days: 365),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: p.border),
          boxShadow: [
            BoxShadow(
              color: p.shadow,
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        textStyle: AppTypography.sans(
          color: p.text,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      );

  static DialogThemeData _dialog(ThadamPalette p) => DialogThemeData(
    backgroundColor: p.surface,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppConstants.largeRadius),
    ),
    titleTextStyle: AppTypography.display(color: p.text, fontSize: 18),
    contentTextStyle: AppTypography.sans(
      color: p.textMuted,
      fontSize: 15,
      height: 1.45,
    ),
  );

  static BottomSheetThemeData _bottomSheet(ThadamPalette p) =>
      BottomSheetThemeData(
        backgroundColor: p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppConstants.largeRadius),
          ),
        ),
      );

  static AppBarTheme _appBar(ThadamPalette p, bool minimal) => AppBarTheme(
    backgroundColor: p.background,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    scrolledUnderElevation: 0,
    iconTheme: IconThemeData(color: p.text),
    titleTextStyle: AppTypography.display(
      color: p.text,
      fontSize: AppTypography.pageTitleSize(minimal),
    ),
  );

  static InputDecorationTheme _inputDecoration(ThadamPalette p) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppConstants.pillRadius),
      borderSide: BorderSide.none,
    );
    return InputDecorationTheme(
      filled: true,
      fillColor: p.surfaceRaised,
      border: border,
      enabledBorder: border,
      focusedBorder: border,
      contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
    );
  }

  static ChipThemeData _chip(ThadamPalette p) => ChipThemeData(
    backgroundColor: p.surfaceRaised,
    selectedColor: p.accent,
    side: BorderSide.none,
    labelStyle: AppTypography.display(color: p.text, fontSize: 12),
    secondaryLabelStyle: AppTypography.display(color: p.onAccent, fontSize: 12),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppConstants.pillRadius),
    ),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
  );

  static CardThemeData _card(ThadamPalette p) => CardThemeData(
    elevation: 0,
    surfaceTintColor: Colors.transparent,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppConstants.cardRadius),
    ),
    color: p.surface,
  );

  static TextButtonThemeData _textButton(ThadamPalette p) =>
      TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.accent,
          textStyle: AppTypography.display(fontSize: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppConstants.pillRadius),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        ),
      );

  static ElevatedButtonThemeData _elevatedButton(ThadamPalette p) =>
      ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: p.accent,
          foregroundColor: p.onAccent,
          elevation: 0,
          shadowColor: Colors.transparent,
          side: BorderSide.none,
          textStyle: AppTypography.display(fontSize: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppConstants.pillRadius),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
        ),
      );

  static FloatingActionButtonThemeData _floatingActionButton(ThadamPalette p) =>
      FloatingActionButtonThemeData(
        backgroundColor: p.accent,
        foregroundColor: p.onAccent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppConstants.pillRadius),
          side: BorderSide.none,
        ),
      );

  static OutlinedButtonThemeData _outlinedButton(ThadamPalette p) =>
      OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.text,
          side: BorderSide(color: p.border),
          textStyle: AppTypography.display(fontSize: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppConstants.pillRadius),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
        ),
      );

  static WidgetStateProperty<Color> _whenSelected(Color on, Color off) =>
      WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? on : off,
      );

  static SwitchThemeData _switch(ThadamPalette p) => SwitchThemeData(
    thumbColor: _whenSelected(p.onAccent, p.textMuted),
    trackColor: _whenSelected(p.accent, p.surfaceRaised),
    trackOutlineColor: WidgetStateProperty.all(p.border),
    overlayColor: WidgetStateProperty.all(Colors.transparent),
  );

  static CheckboxThemeData _checkbox(ThadamPalette p) => CheckboxThemeData(
    fillColor: _whenSelected(p.accent, Colors.transparent),
    checkColor: WidgetStateProperty.all(p.onAccent),
    side: BorderSide(color: p.border, width: 1.5),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
  );

  static RadioThemeData _radio(ThadamPalette p) =>
      RadioThemeData(fillColor: _whenSelected(p.accent, p.textMuted));

  static SliderThemeData _slider(ThadamPalette p) => SliderThemeData(
    activeTrackColor: p.accent,
    inactiveTrackColor: p.surfaceRaised,
    thumbColor: p.accent,
    overlayColor: Colors.transparent,
    valueIndicatorColor: p.accent,
    valueIndicatorTextStyle: AppTypography.display(
      color: p.onAccent,
      fontSize: 13,
    ),
    trackHeight: 4,
  );

  static TabBarThemeData _tabBar(ThadamPalette p) => TabBarThemeData(
    labelColor: p.text,
    unselectedLabelColor: p.textMuted,
    labelStyle: AppTypography.display(fontSize: 13),
    unselectedLabelStyle: AppTypography.display(fontSize: 13),
    indicatorColor: p.accent,
    dividerColor: Colors.transparent,
    overlayColor: WidgetStateProperty.all(Colors.transparent),
  );

  static SnackBarThemeData _snackBar(ThadamPalette p) => SnackBarThemeData(
    backgroundColor: p.surfaceRaised,
    contentTextStyle: AppTypography.sans(color: p.text, fontSize: 14),
    actionTextColor: p.accent,
    behavior: SnackBarBehavior.floating,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppConstants.denseRadius),
      side: BorderSide(color: p.border),
    ),
  );

  static PopupMenuThemeData _popupMenu(ThadamPalette p) => PopupMenuThemeData(
    color: p.surface,
    surfaceTintColor: Colors.transparent,
    textStyle: AppTypography.sans(color: p.text, fontSize: 14),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppConstants.denseRadius),
    ),
  );

  static ListTileThemeData _listTile(ThadamPalette p) => ListTileThemeData(
    iconColor: p.textMuted,
    textColor: p.text,
    titleTextStyle: AppTypography.sans(
      color: p.text,
      fontSize: 16,
      fontWeight: FontWeight.w500,
    ),
    subtitleTextStyle: AppTypography.sans(color: p.textMuted, fontSize: 13),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppConstants.denseRadius),
    ),
  );

  static const PageTransitionsTheme _pageTransitions = PageTransitionsTheme(
    builders: {
      TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
    },
  );
}

class _InstantTransitions extends PageTransitionsBuilder {
  const _InstantTransitions();

  @override
  Duration get transitionDuration => Duration.zero;

  @override
  Duration get reverseTransitionDuration => Duration.zero;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => child;
}
