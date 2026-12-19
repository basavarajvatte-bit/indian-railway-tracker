import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/settings/app_settings.dart';
import '../services/settings_store.dart';

/// Holds the user's choices and writes them to the device whenever they change.
class SettingsController extends StateNotifier<AppSettings> {
  SettingsController(this._store, AppSettings initial) : super(initial);

  final SettingsStore _store;

  Future<void> setLanguage(Locale? locale) async {
    state = locale == null
        ? state.copyWith(clearLanguage: true)
        : state.copyWith(languageCode: locale.languageCode);
    await _store.save(state);
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
    await _store.save(state);
  }

  Future<void> setReminderLeadMinutes(int minutes) async {
    state = state.copyWith(reminderLeadMinutes: minutes);
    await _store.save(state);
  }
}

final Provider<SettingsStore> settingsStoreProvider = Provider<SettingsStore>(
  (Ref ref) => const SettingsStore(),
);

/// Overridden in `main()` with the settings already read from the device, so the
/// first frame is drawn in the right language and theme.
final StateNotifierProvider<SettingsController, AppSettings>
settingsControllerProvider =
    StateNotifierProvider<SettingsController, AppSettings>((Ref ref) {
      return SettingsController(
        ref.watch(settingsStoreProvider),
        const AppSettings(),
      );
    });

final Provider<AppSettings> initialSettingsProvider = Provider<AppSettings>(
  (Ref ref) => const AppSettings(),
);
