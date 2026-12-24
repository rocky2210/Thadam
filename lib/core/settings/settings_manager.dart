import 'package:flutter/material.dart';
import 'package:thadam/core/settings/settings_enums.dart';
import 'package:thadam/core/settings/settings_keys.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Every user preference for Thadam. Singleton + ChangeNotifier.
class SettingsManager extends ChangeNotifier {
  static final SettingsManager _instance = SettingsManager._internal();
  factory SettingsManager() => _instance;
  SettingsManager._internal();

  SharedPreferences? _prefs;
  Future<SharedPreferences> _getPrefs() async =>
      _prefs ??= await SharedPreferences.getInstance();

  // ─── Declarations ──────────────────────────────────────────────────────────

  // Multi-service
  final _activeProvider = EnumSetting(
    SettingsKeys.activeProvider,
    AppServiceProvider.anilist,
    AppServiceProvider.values,
  );

  final _notificationSound = EnumSetting(
    SettingsKeys.notificationSound,
    AppSound.off,
    AppSound.values,
  );
  final _listSound = EnumSetting(
    SettingsKeys.listSound,
    AppSound.off,
    AppSound.values,
  );

  AppSound get notificationSound => _notificationSound.value;
  AppSound get listSound => _listSound.value;
  Future<void> setNotificationSound(AppSound value) =>
      _apply(_notificationSound, value);
  Future<void> setListSound(AppSound value) => _apply(_listSound, value);

  final _malStreaming = StringListSetting(
    'myanimelist.streamingServices',
    const [],
  );
  StringListSetting get _streamingServices =>
      activeProvider == AppServiceProvider.myanimelist
      ? _malStreaming
      : _aniStreaming;
  final _aniStreaming = StringListSetting(
    SettingsKeys.streamingServices,
    const [],
  );

  // Appearance
  final _themeMode = EnumSetting(
    SettingsKeys.themeMode,
    AppThemeMode.dark,
    AppThemeMode.values,
  );
  final _darkThemeId = StringSetting(SettingsKeys.darkThemeId, 'default');
  final _lightThemeId = StringSetting(SettingsKeys.lightThemeId, 'default');
  final _minimalBrowseScores = BoolSetting(
    SettingsKeys.minimalBrowseScores,
    false,
  );
  final _minimalBrowseStatus = BoolSetting(
    SettingsKeys.minimalBrowseStatus,
    false,
  );
  final _minimalDesign = BoolSetting(SettingsKeys.minimalDesign, false);
  final _accentOverride = IntSetting(SettingsKeys.accentOverride, 0);
  final _displayFontFamily = StringSetting(
    SettingsKeys.displayFontFamily,
    'Google Sans',
  );
  final _bodyFontFamily = StringSetting(
    SettingsKeys.bodyFontFamily,
    'Google Sans',
  );

  final _aniListLayout = _ProviderLayout('');
  final _mangaBakaLayout = _ProviderLayout('mangabaka.');
  static const simklViews = {
    'movies': 'Movies',
    'tv': 'TV series',
    'anime': 'Anime',
  };
  final _simklStart = StringSetting('simkl.startView', 'movies');
  final _simklListStart = StringSetting('simkl.listStartView', 'default');
  final _simklTabs = {
    for (final key in simklViews.keys)
      key: StringSetting('simkl.$key.defaultTab', 'ALL'),
  };
  String get simklStart => _simklStart.value;
  String get simklListStart => _simklListStart.value;
  String simklTab(String kind) => _simklTabs[kind]!.value;
  Future<void> setSimklStart(String value) => _apply(_simklStart, value);
  Future<void> setSimklListStart(String value) =>
      _apply(_simklListStart, value);
  Future<void> setSimklTab(String kind, String value) =>
      _apply(_simklTabs[kind]!, value);

  final _simklLayout = _ProviderLayout('simkl.');
  final _malLayout = _ProviderLayout('myanimelist.');
  _ProviderLayout get _layout => switch (activeProvider) {
    AppServiceProvider.anilist => _aniListLayout,
    AppServiceProvider.mangabaka => _mangaBakaLayout,
    AppServiceProvider.simkl => _simklLayout,
    AppServiceProvider.myanimelist => _malLayout,
  };

  _ProviderLayout get _titleLayout =>
      activeProvider == AppServiceProvider.mangabaka ? _aniListLayout : _layout;

  EnumSetting<AppListStyle> get _animeListStyle => _titleLayout.animeListStyle;

  // Grid columns
  IntSetting get _animeGridColumnCount => _titleLayout.animeGridColumnCount;

  // General
  final _defaultTitleLanguage = EnumSetting(
    SettingsKeys.defaultTitleLanguage,
    TitleLanguage.romaji,
    TitleLanguage.values,
  );
  final _showTooltips = BoolSetting(SettingsKeys.showTooltips, true);
  final _autoFocusBrowseSearch = BoolSetting(
    SettingsKeys.autoFocusBrowseSearch,
    false,
  );
  final _autoSuggestSearch = BoolSetting(SettingsKeys.autoSuggestSearch, true);

  // List customization
  final _scoreFormat = EnumSetting(
    SettingsKeys.scoreFormat,
    ScoreFormat.point10,
    ScoreFormat.values,
  );
  final _showAiringInList = BoolSetting(SettingsKeys.showAiringInList, true);

  StringSetting get _animeDefaultTab => _titleLayout.animeDefaultTab;
  final _mangaBakaDefaultTab = StringSetting('mangabaka.defaultTab', 'ALL');
  StringSetting get _mangaDefaultTab => _titleLayout.mangaDefaultTab;

  // Content
  final _showAdultContent = BoolSetting(SettingsKeys.showAdultContent, true);
  final _blurAdultContent = BoolSetting(SettingsKeys.blurAdultContent, false);

  late final List<SettingValue<Object?>> _all = [
    _activeProvider,
    _notificationSound,
    _listSound,
    ..._aniListLayout.values,
    ..._mangaBakaLayout.values,
    _simklStart,
    _simklListStart,
    ..._simklTabs.values,
    ..._simklLayout.values,
    ..._malLayout.values,
    _aniStreaming,
    _malStreaming,
    _themeMode,
    _darkThemeId,
    _lightThemeId,
    _minimalDesign,
    _minimalBrowseScores,
    _minimalBrowseStatus,
    _accentOverride,
    _displayFontFamily,
    _bodyFontFamily,
    _defaultTitleLanguage,
    _showTooltips,
    _autoFocusBrowseSearch,
    _autoSuggestSearch,
    _scoreFormat,
    _showAiringInList,

    _mangaBakaDefaultTab,
    _showAdultContent,
    _blurAdultContent,
  ];

  // ─── Lifecycle ─────────────────────────────────────────────────────────────

  Future<void> init() async {
    final prefs = await _getPrefs();
    for (final s in _all) {
      s.load(prefs);
    }
    notifyListeners();
  }

  Future<void> _apply<T>(SettingValue<T> setting, T value) async {
    if (!setting.set(value)) return;
    notifyListeners();
    try {
      final prefs = await _getPrefs();
      await setting.persist(prefs);
    } catch (_) {}
  }

  // ─── Multi-Service Provider ────────────────────────────────────────────────

  AppServiceProvider get activeProvider => _activeProvider.value;
  Future<void> setActiveProvider(AppServiceProvider p) =>
      _apply(_activeProvider, p);

  bool _showWelcome = false;
  bool get showWelcome => _showWelcome;

  Future<void> prepareWelcome({required bool hasAccount}) async {
    final prefs = await _getPrefs();
    final completed = prefs.getBool(SettingsKeys.welcomeComplete);
    // Older installations have no welcome flag. Preserve their saved setup.
    final existing =
        completed == null &&
        (hasAccount || _all.any((setting) => prefs.containsKey(setting.key)));
    _showWelcome = !(completed ?? existing);
    if (completed == null) {
      await prefs.setBool(SettingsKeys.welcomeComplete, existing);
    }
  }

  Future<void> finishWelcome() async {
    final prefs = await _getPrefs();
    await _activeProvider.persist(prefs);
    await prefs.setBool(SettingsKeys.welcomeComplete, true);
    _showWelcome = false;
    notifyListeners();
  }

  // ─── Appearance ────────────────────────────────────────────────────────────

  AppThemeMode get themeMode => _themeMode.value;
  Future<void> setThemeMode(AppThemeMode v) => _apply(_themeMode, v);

  String get darkThemeId => _darkThemeId.value;
  Future<void> setDarkThemeId(String id) => _apply(_darkThemeId, id);

  String get lightThemeId => _lightThemeId.value;
  Future<void> setLightThemeId(String id) => _apply(_lightThemeId, id);

  bool get minimalBrowseScores => _minimalBrowseScores.value;
  bool get minimalBrowseStatus => _minimalBrowseStatus.value;
  Future<void> setMinimalBrowseScores(bool value) =>
      _apply(_minimalBrowseScores, value);
  Future<void> setMinimalBrowseStatus(bool value) =>
      _apply(_minimalBrowseStatus, value);

  bool get minimalDesign => _minimalDesign.value;
  Future<void> setMinimalDesign(bool value) => _apply(_minimalDesign, value);

  int get accentOverride => _accentOverride.value;
  Future<void> setAccentOverride(int argb) => _apply(_accentOverride, argb);

  List<String> get streamingServices =>
      List.unmodifiable(_streamingServices.value);

  Future<void> setStreamingService(String service, bool selected) {
    final names = _streamingServices.value.toSet();
    if (selected ? !names.add(service) : !names.remove(service)) {
      return Future<void>.value();
    }
    return _apply(_streamingServices, names.toList());
  }

  String get displayFontFamily => _displayFontFamily.value;
  Future<void> setDisplayFontFamily(String font) =>
      _apply(_displayFontFamily, font);

  String get bodyFontFamily => _bodyFontFamily.value;
  Future<void> setBodyFontFamily(String font) => _apply(_bodyFontFamily, font);

  // ─── List styles ───────────────────────────────────────────────────────────

  AppListStyle get listStyle => _layout.listStyle.value;
  Future<void> setListStyle(AppListStyle s) => _apply(_layout.listStyle, s);

  AppListStyle get animeListStyle => _animeListStyle.value;
  Future<void> setAnimeListStyle(AppListStyle s) => _apply(_animeListStyle, s);

  AppListStyle get mangaListStyle => _layout.mangaListStyle.value;
  Future<void> setMangaListStyle(AppListStyle s) =>
      _apply(_layout.mangaListStyle, s);

  AppListStyle get browseListStyle => _layout.browseListStyle.value;
  Future<void> setBrowseListStyle(AppListStyle s) =>
      _apply(_layout.browseListStyle, s);

  bool get separateListStyles => _layout.separateListStyles.value;
  Future<void> setSeparateListStyles(bool v) =>
      _apply(_layout.separateListStyles, v);

  AppListStyle get resolvedAnimeListStyle =>
      separateListStyles ? animeListStyle : listStyle;
  AppListStyle get resolvedMangaListStyle =>
      separateListStyles ? mangaListStyle : listStyle;
  AppListStyle get resolvedBrowseListStyle =>
      separateListStyles ? browseListStyle : listStyle;

  // ─── Grid columns ──────────────────────────────────────────────────────────

  int get gridColumnCount => _layout.gridColumnCount.value;
  Future<void> setGridColumnCount(int v) => _apply(_layout.gridColumnCount, v);

  bool get separateGridColumnCounts => _layout.separateGridColumnCounts.value;
  Future<void> setSeparateGridColumnCounts(bool v) =>
      _apply(_layout.separateGridColumnCounts, v);

  int get animeGridColumnCount => _animeGridColumnCount.value;
  Future<void> setAnimeGridColumnCount(int v) =>
      _apply(_animeGridColumnCount, v);

  int get mangaGridColumnCount => _layout.mangaGridColumnCount.value;
  Future<void> setMangaGridColumnCount(int v) =>
      _apply(_layout.mangaGridColumnCount, v);

  int get browseGridColumnCount => _layout.browseGridColumnCount.value;
  Future<void> setBrowseGridColumnCount(int v) =>
      _apply(_layout.browseGridColumnCount, v);

  int get resolvedAnimeGridColumnCount =>
      separateGridColumnCounts ? animeGridColumnCount : gridColumnCount;
  int get resolvedMangaGridColumnCount =>
      separateGridColumnCounts ? mangaGridColumnCount : gridColumnCount;
  int get resolvedBrowseGridColumnCount =>
      separateGridColumnCounts ? browseGridColumnCount : gridColumnCount;

  // ─── General ───────────────────────────────────────────────────────────────

  AppStartPage get defaultStartPage => _layout.defaultStartPage.value;
  Future<void> setDefaultStartPage(AppStartPage p) =>
      _apply(_layout.defaultStartPage, p);

  List<AppStartPage> get navigationOrder {
    final byName = {for (final page in AppStartPage.values) page.name: page};
    return {
      for (final name in _layout.navigationOrder.value)
        if (byName[name] case final page?) page,
      ...AppStartPage.values,
    }.toList();
  }

  Future<void> setNavigationOrder(List<AppStartPage> pages) => _apply(
    _layout.navigationOrder,
    {...pages, ...AppStartPage.values}.map((page) => page.name).toList(),
  );

  TitleLanguage get defaultTitleLanguage => _defaultTitleLanguage.value;
  Future<void> setDefaultTitleLanguage(TitleLanguage l) =>
      _apply(_defaultTitleLanguage, l);

  LandscapeNavPosition get landscapeNavPosition =>
      _layout.landscapeNavPosition.value;
  Future<void> setLandscapeNavPosition(LandscapeNavPosition p) =>
      _apply(_layout.landscapeNavPosition, p);

  bool get showTooltips => _showTooltips.value;
  Future<void> setShowTooltips(bool v) => _apply(_showTooltips, v);

  bool get autoFocusBrowseSearch => _autoFocusBrowseSearch.value;
  Future<void> setAutoFocusBrowseSearch(bool v) =>
      _apply(_autoFocusBrowseSearch, v);

  bool get autoSuggestSearch => _autoSuggestSearch.value;
  Future<void> setAutoSuggestSearch(bool v) => _apply(_autoSuggestSearch, v);

  bool get floatingNavigation =>
      !minimalDesign && navBarStyle == NavBarStyle.floating;

  NavBarStyle get navBarStyle => _layout.navBarStyle.value;
  Future<void> setNavBarStyle(NavBarStyle v) => _apply(_layout.navBarStyle, v);

  // ─── List customization ────────────────────────────────────────────────────

  ScoreFormat get scoreFormat => _scoreFormat.value;
  Future<void> setScoreFormat(ScoreFormat f) => _apply(_scoreFormat, f);

  bool get showScoreInList => _layout.showScoreInList.value;
  Future<void> setShowScoreInList(bool v) => _apply(_layout.showScoreInList, v);

  bool get showProgressInList => _layout.showProgressInList.value;
  Future<void> setShowProgressInList(bool v) =>
      _apply(_layout.showProgressInList, v);

  bool get showAiringInList => _showAiringInList.value;
  Future<void> setShowAiringInList(bool v) => _apply(_showAiringInList, v);

  bool get showListTabCounts => _layout.showListTabCounts.value;
  Future<void> setShowListTabCounts(bool v) =>
      _apply(_layout.showListTabCounts, v);

  bool get showQuickProgress => _layout.showQuickProgress.value;
  Future<void> setShowQuickProgress(bool v) =>
      _apply(_layout.showQuickProgress, v);

  bool get showRemainingProgress => _layout.showRemainingProgress.value;
  Future<void> setShowRemainingProgress(bool v) =>
      _apply(_layout.showRemainingProgress, v);

  String get animeDefaultTab => _animeDefaultTab.value;
  Future<void> setAnimeDefaultTab(String tab) => _apply(_animeDefaultTab, tab);

  String get mangaBakaDefaultTab => _mangaBakaDefaultTab.value;
  Future<void> setMangaBakaDefaultTab(String tab) =>
      _apply(_mangaBakaDefaultTab, tab);
  String get mangaDefaultTab => _mangaDefaultTab.value;
  Future<void> setMangaDefaultTab(String tab) => _apply(_mangaDefaultTab, tab);

  int get compactGridTitleRows => _layout.compactGridTitleRows.value;
  Future<void> setCompactGridTitleRows(int v) =>
      _apply(_layout.compactGridTitleRows, v);

  // ─── Content ───────────────────────────────────────────────────────────────

  bool get showAdultContent => _showAdultContent.value;
  bool allowsMedia(bool? isAdult) => showAdultContent || isAdult == false;
  Future<void> setShowAdultContent(bool v) => _apply(_showAdultContent, v);

  bool get blurAdultContent => _blurAdultContent.value;
  Future<void> setBlurAdultContent(bool v) => _apply(_blurAdultContent, v);
}

/// Preserve the original AniList preference keys while keeping provider
/// layout choices independent.
class _ProviderLayout {
  final String prefix;
  _ProviderLayout(this.prefix);
  String key(String name) => '$prefix$name';
  late final animeDefaultTab = StringSetting(
    key(SettingsKeys.animeDefaultTab),
    'CURRENT',
  );
  late final mangaDefaultTab = StringSetting(
    key(SettingsKeys.mangaDefaultTab),
    'CURRENT',
  );
  late final animeGridColumnCount = IntSetting(
    key(SettingsKeys.animeGridColumnCount),
    0,
  );
  late final animeListStyle = EnumSetting(
    key(SettingsKeys.animeListStyle),
    AppListStyle.compactGrid,
    AppListStyle.values,
  );
  late final listStyle = EnumSetting(
    key(SettingsKeys.listStyle),
    AppListStyle.compactGrid,
    AppListStyle.values,
  );
  late final mangaListStyle = EnumSetting(
    key(SettingsKeys.mangaListStyle),
    AppListStyle.compactGrid,
    AppListStyle.values,
  );
  late final browseListStyle = EnumSetting(
    key(SettingsKeys.browseListStyle),
    AppListStyle.compactGrid,
    AppListStyle.values,
  );
  late final separateListStyles = BoolSetting(
    key(SettingsKeys.separateListStyles),
    false,
  );
  late final gridColumnCount = IntSetting(key(SettingsKeys.gridColumnCount), 0);
  late final mangaGridColumnCount = IntSetting(
    key(SettingsKeys.mangaGridColumnCount),
    0,
  );
  late final browseGridColumnCount = IntSetting(
    key(SettingsKeys.browseGridColumnCount),
    0,
  );
  late final separateGridColumnCounts = BoolSetting(
    key(SettingsKeys.separateGridColumnCounts),
    false,
  );
  late final defaultStartPage = EnumSetting(
    key(SettingsKeys.defaultStartPage),
    AppStartPage.home,
    AppStartPage.values,
  );
  late final navigationOrder = StringListSetting(
    key(SettingsKeys.navigationOrder),
    const [],
  );
  late final navBarStyle = EnumSetting(
    key(SettingsKeys.navBarStyle),
    NavBarStyle.floating,
    NavBarStyle.values,
  );
  late final landscapeNavPosition = EnumSetting(
    key(SettingsKeys.landscapeNavPosition),
    LandscapeNavPosition.left,
    LandscapeNavPosition.values,
  );
  late final showScoreInList = BoolSetting(
    key(SettingsKeys.showScoreInList),
    true,
  );
  late final showProgressInList = BoolSetting(
    key(SettingsKeys.showProgressInList),
    true,
  );
  late final showListTabCounts = BoolSetting(
    key(SettingsKeys.showListTabCounts),
    true,
  );
  late final showQuickProgress = BoolSetting(
    key(SettingsKeys.showQuickProgress),
    true,
  );
  late final showRemainingProgress = BoolSetting(
    key(SettingsKeys.showRemainingProgress),
    false,
  );
  late final compactGridTitleRows = IntSetting(
    key(SettingsKeys.compactGridTitleRows),
    1,
    min: 1,
    max: 3,
  );

  List<SettingValue<Object?>> get values => [
    animeDefaultTab,
    mangaDefaultTab,
    animeGridColumnCount,
    animeListStyle,
    listStyle,
    mangaListStyle,
    browseListStyle,
    separateListStyles,
    gridColumnCount,
    mangaGridColumnCount,
    browseGridColumnCount,
    separateGridColumnCounts,
    defaultStartPage,
    navigationOrder,
    navBarStyle,
    landscapeNavPosition,
    showScoreInList,
    showProgressInList,
    showListTabCounts,
    showQuickProgress,
    showRemainingProgress,
    compactGridTitleRows,
  ];
}
