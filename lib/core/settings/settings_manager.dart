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

  final _streamingServices = StringListSetting(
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
  final _accentOverride = IntSetting(SettingsKeys.accentOverride, 0);
  final _displayFontFamily = StringSetting(
    SettingsKeys.displayFontFamily,
    'Google Sans',
  );
  final _bodyFontFamily = StringSetting(
    SettingsKeys.bodyFontFamily,
    'Google Sans',
  );

  // List styles
  final _listStyle = EnumSetting(
    SettingsKeys.listStyle,
    AppListStyle.compactGrid,
    AppListStyle.values,
  );
  final _animeListStyle = EnumSetting(
    SettingsKeys.animeListStyle,
    AppListStyle.compactGrid,
    AppListStyle.values,
  );
  final _mangaListStyle = EnumSetting(
    SettingsKeys.mangaListStyle,
    AppListStyle.compactGrid,
    AppListStyle.values,
  );
  final _browseListStyle = EnumSetting(
    SettingsKeys.browseListStyle,
    AppListStyle.compactGrid,
    AppListStyle.values,
  );
  final _separateListStyles = BoolSetting(
    SettingsKeys.separateListStyles,
    false,
  );

  // Grid columns
  final _gridColumnCount = IntSetting(SettingsKeys.gridColumnCount, 0);
  final _animeGridColumnCount = IntSetting(
    SettingsKeys.animeGridColumnCount,
    0,
  );
  final _mangaGridColumnCount = IntSetting(
    SettingsKeys.mangaGridColumnCount,
    0,
  );
  final _browseGridColumnCount = IntSetting(
    SettingsKeys.browseGridColumnCount,
    0,
  );
  final _separateGridColumnCounts = BoolSetting(
    SettingsKeys.separateGridColumnCounts,
    false,
  );

  // General
  final _defaultStartPage = EnumSetting(
    SettingsKeys.defaultStartPage,
    AppStartPage.home,
    AppStartPage.values,
  );
  final _navigationOrder = StringListSetting(
    SettingsKeys.navigationOrder,
    const [],
  );
  final _defaultTitleLanguage = EnumSetting(
    SettingsKeys.defaultTitleLanguage,
    TitleLanguage.romaji,
    TitleLanguage.values,
  );
  final _landscapeNavPosition = EnumSetting(
    SettingsKeys.landscapeNavPosition,
    LandscapeNavPosition.left,
    LandscapeNavPosition.values,
  );
  final _showTooltips = BoolSetting(SettingsKeys.showTooltips, true);
  final _autoFocusBrowseSearch = BoolSetting(
    SettingsKeys.autoFocusBrowseSearch,
    false,
  );
  final _autoSuggestSearch = BoolSetting(SettingsKeys.autoSuggestSearch, true);
  final _navBarStyle = EnumSetting(
    SettingsKeys.navBarStyle,
    NavBarStyle.floating,
    NavBarStyle.values,
  );

  // List customization
  final _scoreFormat = EnumSetting(
    SettingsKeys.scoreFormat,
    ScoreFormat.point10,
    ScoreFormat.values,
  );
  final _showScoreInList = BoolSetting(SettingsKeys.showScoreInList, true);
  final _showProgressInList = BoolSetting(
    SettingsKeys.showProgressInList,
    true,
  );
  final _showAiringInList = BoolSetting(SettingsKeys.showAiringInList, true);
  final _showListTabCounts = BoolSetting(SettingsKeys.showListTabCounts, true);
  final _showQuickProgress = BoolSetting(SettingsKeys.showQuickProgress, true);
  final _showRemainingProgress = BoolSetting(
    SettingsKeys.showRemainingProgress,
    false,
  );
  final _animeDefaultTab = StringSetting(
    SettingsKeys.animeDefaultTab,
    'CURRENT',
  );
  final _mangaDefaultTab = StringSetting(
    SettingsKeys.mangaDefaultTab,
    'CURRENT',
  );
  final _compactGridTitleRows = IntSetting(
    SettingsKeys.compactGridTitleRows,
    1,
    min: 1,
    max: 3,
  );

  // Content
  final _showAdultContent = BoolSetting(SettingsKeys.showAdultContent, true);
  final _blurAdultContent = BoolSetting(SettingsKeys.blurAdultContent, false);

  late final List<SettingValue<Object?>> _all = [
    _activeProvider,
    _streamingServices,
    _themeMode,
    _darkThemeId,
    _lightThemeId,
    _accentOverride,
    _displayFontFamily,
    _bodyFontFamily,
    _listStyle,
    _animeListStyle,
    _mangaListStyle,
    _browseListStyle,
    _separateListStyles,
    _gridColumnCount,
    _animeGridColumnCount,
    _mangaGridColumnCount,
    _browseGridColumnCount,
    _separateGridColumnCounts,
    _defaultStartPage,
    _navigationOrder,
    _defaultTitleLanguage,
    _landscapeNavPosition,
    _showTooltips,
    _autoFocusBrowseSearch,
    _autoSuggestSearch,
    _navBarStyle,
    _scoreFormat,
    _showScoreInList,
    _showProgressInList,
    _showAiringInList,
    _showListTabCounts,
    _showQuickProgress,
    _showRemainingProgress,
    _animeDefaultTab,
    _mangaDefaultTab,
    _compactGridTitleRows,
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

  // ─── Appearance ────────────────────────────────────────────────────────────

  AppThemeMode get themeMode => _themeMode.value;
  Future<void> setThemeMode(AppThemeMode v) => _apply(_themeMode, v);

  String get darkThemeId => _darkThemeId.value;
  Future<void> setDarkThemeId(String id) => _apply(_darkThemeId, id);

  String get lightThemeId => _lightThemeId.value;
  Future<void> setLightThemeId(String id) => _apply(_lightThemeId, id);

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

  AppListStyle get listStyle => _listStyle.value;
  Future<void> setListStyle(AppListStyle s) => _apply(_listStyle, s);

  AppListStyle get animeListStyle => _animeListStyle.value;
  Future<void> setAnimeListStyle(AppListStyle s) => _apply(_animeListStyle, s);

  AppListStyle get mangaListStyle => _mangaListStyle.value;
  Future<void> setMangaListStyle(AppListStyle s) => _apply(_mangaListStyle, s);

  AppListStyle get browseListStyle => _browseListStyle.value;
  Future<void> setBrowseListStyle(AppListStyle s) =>
      _apply(_browseListStyle, s);

  bool get separateListStyles => _separateListStyles.value;
  Future<void> setSeparateListStyles(bool v) => _apply(_separateListStyles, v);

  AppListStyle get resolvedAnimeListStyle =>
      separateListStyles ? animeListStyle : listStyle;
  AppListStyle get resolvedMangaListStyle =>
      separateListStyles ? mangaListStyle : listStyle;
  AppListStyle get resolvedBrowseListStyle =>
      separateListStyles ? browseListStyle : listStyle;

  // ─── Grid columns ──────────────────────────────────────────────────────────

  int get gridColumnCount => _gridColumnCount.value;
  Future<void> setGridColumnCount(int v) => _apply(_gridColumnCount, v);

  bool get separateGridColumnCounts => _separateGridColumnCounts.value;
  Future<void> setSeparateGridColumnCounts(bool v) =>
      _apply(_separateGridColumnCounts, v);

  int get animeGridColumnCount => _animeGridColumnCount.value;
  Future<void> setAnimeGridColumnCount(int v) =>
      _apply(_animeGridColumnCount, v);

  int get mangaGridColumnCount => _mangaGridColumnCount.value;
  Future<void> setMangaGridColumnCount(int v) =>
      _apply(_mangaGridColumnCount, v);

  int get browseGridColumnCount => _browseGridColumnCount.value;
  Future<void> setBrowseGridColumnCount(int v) =>
      _apply(_browseGridColumnCount, v);

  int get resolvedAnimeGridColumnCount =>
      separateGridColumnCounts ? animeGridColumnCount : gridColumnCount;
  int get resolvedMangaGridColumnCount =>
      separateGridColumnCounts ? mangaGridColumnCount : gridColumnCount;
  int get resolvedBrowseGridColumnCount =>
      separateGridColumnCounts ? browseGridColumnCount : gridColumnCount;

  // ─── General ───────────────────────────────────────────────────────────────

  AppStartPage get defaultStartPage => _defaultStartPage.value;
  Future<void> setDefaultStartPage(AppStartPage p) =>
      _apply(_defaultStartPage, p);

  List<AppStartPage> get navigationOrder {
    final byName = {for (final page in AppStartPage.values) page.name: page};
    return {
      for (final name in _navigationOrder.value)
        if (byName[name] case final page?) page,
      ...AppStartPage.values,
    }.toList();
  }

  Future<void> setNavigationOrder(List<AppStartPage> pages) => _apply(
    _navigationOrder,
    {...pages, ...AppStartPage.values}.map((page) => page.name).toList(),
  );

  TitleLanguage get defaultTitleLanguage => _defaultTitleLanguage.value;
  Future<void> setDefaultTitleLanguage(TitleLanguage l) =>
      _apply(_defaultTitleLanguage, l);

  LandscapeNavPosition get landscapeNavPosition => _landscapeNavPosition.value;
  Future<void> setLandscapeNavPosition(LandscapeNavPosition p) =>
      _apply(_landscapeNavPosition, p);

  bool get showTooltips => _showTooltips.value;
  Future<void> setShowTooltips(bool v) => _apply(_showTooltips, v);

  bool get autoFocusBrowseSearch => _autoFocusBrowseSearch.value;
  Future<void> setAutoFocusBrowseSearch(bool v) =>
      _apply(_autoFocusBrowseSearch, v);

  bool get autoSuggestSearch => _autoSuggestSearch.value;
  Future<void> setAutoSuggestSearch(bool v) => _apply(_autoSuggestSearch, v);

  NavBarStyle get navBarStyle => _navBarStyle.value;
  Future<void> setNavBarStyle(NavBarStyle v) => _apply(_navBarStyle, v);

  // ─── List customization ────────────────────────────────────────────────────

  ScoreFormat get scoreFormat => _scoreFormat.value;
  Future<void> setScoreFormat(ScoreFormat f) => _apply(_scoreFormat, f);

  bool get showScoreInList => _showScoreInList.value;
  Future<void> setShowScoreInList(bool v) => _apply(_showScoreInList, v);

  bool get showProgressInList => _showProgressInList.value;
  Future<void> setShowProgressInList(bool v) => _apply(_showProgressInList, v);

  bool get showAiringInList => _showAiringInList.value;
  Future<void> setShowAiringInList(bool v) => _apply(_showAiringInList, v);

  bool get showListTabCounts => _showListTabCounts.value;
  Future<void> setShowListTabCounts(bool v) => _apply(_showListTabCounts, v);

  bool get showQuickProgress => _showQuickProgress.value;
  Future<void> setShowQuickProgress(bool v) => _apply(_showQuickProgress, v);

  bool get showRemainingProgress => _showRemainingProgress.value;
  Future<void> setShowRemainingProgress(bool v) =>
      _apply(_showRemainingProgress, v);

  String get animeDefaultTab => _animeDefaultTab.value;
  Future<void> setAnimeDefaultTab(String tab) => _apply(_animeDefaultTab, tab);

  String get mangaDefaultTab => _mangaDefaultTab.value;
  Future<void> setMangaDefaultTab(String tab) => _apply(_mangaDefaultTab, tab);

  int get compactGridTitleRows => _compactGridTitleRows.value;
  Future<void> setCompactGridTitleRows(int v) =>
      _apply(_compactGridTitleRows, v);

  // ─── Content ───────────────────────────────────────────────────────────────

  bool get showAdultContent => _showAdultContent.value;
  bool allowsMedia(bool? isAdult) => showAdultContent || isAdult == false;
  Future<void> setShowAdultContent(bool v) => _apply(_showAdultContent, v);

  bool get blurAdultContent => _blurAdultContent.value;
  Future<void> setBlurAdultContent(bool v) => _apply(_blurAdultContent, v);
}
