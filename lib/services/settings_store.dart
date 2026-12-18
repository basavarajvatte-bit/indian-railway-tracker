import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/settings/app_settings.dart';

/// Saves the user's choices on the device.
///
/// No account, no server, no personal data: two keys, both about appearance and
/// language. A failure to read them is not worth an error screen, so it falls
/// back to the defaults.
class SettingsStore {
  const SettingsStore();

  static const String _languageKey = 'settings.languageCode';
  static const String _themeKey = 'settings.themeMode';
  static const String _leadKey = 'settings.reminderLeadMinutes';

  Future<AppSettings> load() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? language = prefs.getString(_languageKey);
      final String? themeName = prefs.getString(_themeKey);
      return AppSettings(
        languageCode: language,
        themeMode: _themeFromName(themeName),
        reminderLeadMinutes: prefs.getInt(_leadKey) ?? 30,
      );
    } on Exception {
      return const AppSettings();
    }
  }

  Future<void> save(AppSettings settings) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      if (settings.languageCode == null) {
        await prefs.remove(_languageKey);
      } else {
        await prefs.setString(_languageKey, settings.languageCode!);
      }
      await prefs.setString(_themeKey, settings.themeMode.name);
      await prefs.setInt(_leadKey, settings.reminderLeadMinutes);
    } on Exception {
      // Saving is a convenience; failing it must not break the screen.
    }
  }

  static ThemeMode _themeFromName(String? name) {
    for (final ThemeMode mode in ThemeMode.values) {
      if (mode.name == name) {
        return mode;
      }
    }
    return ThemeMode.system;
  }
}
