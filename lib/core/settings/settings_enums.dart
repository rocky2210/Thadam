import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ─── Enums ────────────────────────────────────────────────────────────────────

enum AppThemeMode { dark, light, system }

enum AppSound {
  off,
  audio1,
  audio2,
  audio3,
  audio4,
  audio5,
  audio6,
  audio7;

  String get label => this == off ? 'Off' : 'Audio $index';
}

enum AppListStyle {
  comfortable, // row, large cover, title + type/status + score
  compact, // row, medium cover, title + type/status
  minimalList, // row, tiny cover, title only
  coverOnlyGrid, // pure grid no title
  compactGrid, // grid + title below
}

extension AppListStyleExtension on AppListStyle {
  bool get isGrid =>
      this == AppListStyle.coverOnlyGrid || this == AppListStyle.compactGrid;

  IconData get icon {
    switch (this) {
      case AppListStyle.comfortable:
        return LucideIcons.panels_top_left;
      case AppListStyle.compact:
        return LucideIcons.list;
      case AppListStyle.minimalList:
        return LucideIcons.menu;
      case AppListStyle.coverOnlyGrid:
        return LucideIcons.grid_2x2;
      case AppListStyle.compactGrid:
        return LucideIcons.layout_grid;
    }
  }

  String get displayName {
    switch (this) {
      case AppListStyle.comfortable:
        return 'Comfortable';
      case AppListStyle.compact:
        return 'Compact';
      case AppListStyle.minimalList:
        return 'Minimal';
      case AppListStyle.coverOnlyGrid:
        return 'Cover Grid';
      case AppListStyle.compactGrid:
        return 'Compact Grid';
    }
  }
}

enum AppStartPage {
  home('Home'),
  list('List'),
  calendar('Calendar'),
  browse('Browse'),
  profile('Profile');

  const AppStartPage(this.label);

  final String label;
}

enum LandscapeNavPosition { bottom, left, right }

enum ScoreFormat {
  point10,
  point10Decimal,
  point100,
  point5,
  point3,
  heart,
  smiley,
}

enum TitleLanguage { romaji, english, native }

enum NavBarStyle { fixed, floating }

enum AppServiceProvider {
  anilist,
  mangabaka,
  myanimelist,
  simkl;

  String get displayName => switch (this) {
    AppServiceProvider.anilist => 'AniList',
    AppServiceProvider.mangabaka => 'MangaBaka',
    AppServiceProvider.myanimelist => 'MyAnimeList',
    AppServiceProvider.simkl => 'Simkl',
  };

  IconData get icon => switch (this) {
    AppServiceProvider.anilist => LucideIcons.tv,
    AppServiceProvider.mangabaka => LucideIcons.book_open,
    AppServiceProvider.myanimelist => LucideIcons.film,
    AppServiceProvider.simkl => LucideIcons.tv,
  };
}

// ─── Setting value base ───────────────────────────────────────────────────────

abstract class SettingValue<T> {
  final String key;
  final T defaultValue;
  T _value;

  SettingValue(this.key, this.defaultValue) : _value = defaultValue;

  T get value => _value;

  /// Returns true when the value actually changed.
  bool set(T newValue) {
    if (_value == newValue) return false;
    _value = newValue;
    return true;
  }

  void reset() => _value = defaultValue;

  void load(SharedPreferences prefs);
  Future<void> persist(SharedPreferences prefs);
}

class BoolSetting extends SettingValue<bool> {
  BoolSetting(super.key, super.defaultValue);

  @override
  void load(SharedPreferences prefs) =>
      _value = prefs.getBool(key) ?? defaultValue;

  @override
  Future<void> persist(SharedPreferences prefs) => prefs.setBool(key, _value);
}

class IntSetting extends SettingValue<int> {
  final int? min;
  final int? max;

  IntSetting(super.key, super.defaultValue, {this.min, this.max});

  @override
  bool set(int newValue) {
    var clamped = newValue;
    if (min != null) clamped = clamped.clamp(min!, max ?? clamped);
    return super.set(clamped);
  }

  @override
  void load(SharedPreferences prefs) =>
      _value = prefs.getInt(key) ?? defaultValue;

  @override
  Future<void> persist(SharedPreferences prefs) => prefs.setInt(key, _value);
}

class StringSetting extends SettingValue<String> {
  StringSetting(super.key, super.defaultValue);

  @override
  void load(SharedPreferences prefs) =>
      _value = prefs.getString(key) ?? defaultValue;

  @override
  Future<void> persist(SharedPreferences prefs) => prefs.setString(key, _value);
}

class StringListSetting extends SettingValue<List<String>> {
  StringListSetting(super.key, super.defaultValue);

  @override
  void load(SharedPreferences prefs) =>
      _value = prefs.getStringList(key) ?? defaultValue;

  @override
  Future<void> persist(SharedPreferences prefs) =>
      prefs.setStringList(key, _value);
}

class EnumSetting<E extends Enum> extends SettingValue<E> {
  final List<E> values;

  EnumSetting(super.key, super.defaultValue, this.values);

  @override
  void load(SharedPreferences prefs) {
    final name = prefs.getString(key);
    _value = values.firstWhere(
      (e) => e.name == name,
      orElse: () => defaultValue,
    );
  }

  @override
  Future<void> persist(SharedPreferences prefs) =>
      prefs.setString(key, _value.name);
}
