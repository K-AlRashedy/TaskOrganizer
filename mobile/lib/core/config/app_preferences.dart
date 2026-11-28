import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_constants.dart';

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('sharedPreferencesProvider must be overridden in main()');
});

class AppPreferencesState {
  const AppPreferencesState({
    required this.locale,
    required this.themeMode,
  });

  final Locale locale;
  final ThemeMode themeMode;

  bool get isArabic => locale.languageCode == 'ar';

  AppPreferencesState copyWith({
    Locale? locale,
    ThemeMode? themeMode,
  }) {
    return AppPreferencesState(
      locale: locale ?? this.locale,
      themeMode: themeMode ?? this.themeMode,
    );
  }
}

class AppPreferencesNotifier extends StateNotifier<AppPreferencesState> {
  AppPreferencesNotifier(this._prefs)
      : super(
          AppPreferencesState(
            locale: Locale(_prefs.getString(AppConstants.prefLocale) ?? 'ar'),
            themeMode: _decodeTheme(_prefs.getString(AppConstants.prefThemeMode)),
          ),
        );

  final SharedPreferences _prefs;

  static ThemeMode _decodeTheme(String? raw) {
    switch (raw) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  Future<void> setLocale(Locale locale) async {
    state = state.copyWith(locale: locale);
    await _prefs.setString(AppConstants.prefLocale, locale.languageCode);
  }

  Future<void> toggleLanguage() async {
    final next = state.isArabic ? const Locale('en') : const Locale('ar');
    await setLocale(next);
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
    final raw = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    await _prefs.setString(AppConstants.prefThemeMode, raw);
  }
}

final appPreferencesProvider =
    StateNotifierProvider<AppPreferencesNotifier, AppPreferencesState>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return AppPreferencesNotifier(prefs);
});
