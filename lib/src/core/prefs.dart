import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What counts as low stock until the operator says otherwise; the web admin
/// starts from the same number.
const kDefaultLowStock = 5;

/// Theme mode, app language and the low-stock line. Per-device preferences, so SharedPreferences
/// is the right home — nothing here needs to reach the server.
class PrefsController extends Notifier<AppPrefs> {
  static const _kTheme = 'komero_theme_mode';
  static const _kLocale = 'komero_locale';
  static const _kLowStock = 'komero_low_stock';

  @override
  AppPrefs build() {
    Future.microtask(_load);

    return const AppPrefs();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();

    state = AppPrefs(
      themeMode: _themeFromName(p.getString(_kTheme)),
      // null locale = follow the device, which is what most operators want.
      localeCode: p.getString(_kLocale),
      lowStock: p.getInt(_kLowStock) ?? kDefaultLowStock,
    );
  }

  /// Straight from disk, for a caller that may run before [_load] has.
  static Future<int> storedLowStock() async =>
      (await SharedPreferences.getInstance()).getInt(_kLowStock) ??
      kDefaultLowStock;

  // ponytail: per phone, as the web keeps it per browser; move it to a store
  // setting when the backend has one.
  Future<void> setLowStock(int units) async {
    state = state.copyWith(lowStock: units);
    await (await SharedPreferences.getInstance()).setInt(_kLowStock, units);
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
    (await SharedPreferences.getInstance()).setString(_kTheme, mode.name);
  }

  Future<void> setLocale(String? code) async {
    state = AppPrefs(
      themeMode: state.themeMode,
      localeCode: code,
      lowStock: state.lowStock,
    );

    final p = await SharedPreferences.getInstance();

    if (code == null) {
      await p.remove(_kLocale);
    } else {
      await p.setString(_kLocale, code);
    }
  }

  static ThemeMode _themeFromName(String? name) => switch (name) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };
}

@immutable
class AppPrefs {
  const AppPrefs({
    this.themeMode = ThemeMode.system,
    this.localeCode,
    this.lowStock = kDefaultLowStock,
  });

  final ThemeMode themeMode;

  /// `en` | `ka` | `ru`, or null to follow the device.
  final String? localeCode;

  /// 1 up to this many units is "low".
  final int lowStock;

  Locale? get locale => localeCode == null ? null : Locale(localeCode!);

  AppPrefs copyWith({
    ThemeMode? themeMode,
    String? localeCode,
    int? lowStock,
  }) => AppPrefs(
        themeMode: themeMode ?? this.themeMode,
        localeCode: localeCode ?? this.localeCode,
        lowStock: lowStock ?? this.lowStock,
      );
}

final prefsProvider = NotifierProvider<PrefsController, AppPrefs>(PrefsController.new);

/// The three languages the storefront and admin ship with (commerce/i18n.config.ts).
const kSupportedLocales = [Locale('en'), Locale('ka'), Locale('ru')];

/// Each language in its own script - an operator looking for Georgian scans
/// for its own name, not for "Georgian".
const kLanguageNames = {'en': 'English', 'ka': 'ქართული', 'ru': 'Русский'};

/// Regional-indicator flag emoji. Android (Noto Color Emoji) and iOS both
/// render these natively, so there is no flag asset to ship, scale or theme.
const kLanguageFlags = {
  'en': '\u{1F1EC}\u{1F1E7}',
  'ka': '\u{1F1EC}\u{1F1EA}',
  'ru': '\u{1F1F7}\u{1F1FA}',
};
