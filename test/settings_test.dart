import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/core/settings/app_settings.dart';
import 'package:railpath/services/settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'a fresh install has no language choice and follows the device theme',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      const SettingsStore store = SettingsStore();

      final AppSettings settings = await store.load();

      expect(settings.languageCode, isNull);
      expect(settings.locale, isNull);
      expect(settings.themeMode, ThemeMode.system);
    },
  );

  test('saves and reads back the language and theme', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    const SettingsStore store = SettingsStore();

    await store.save(
      const AppSettings(languageCode: 'mr', themeMode: ThemeMode.dark),
    );
    final AppSettings restored = await store.load();

    expect(restored.languageCode, 'mr');
    expect(restored.locale, const Locale('mr'));
    expect(restored.themeMode, ThemeMode.dark);
  });

  test('going back to the device language clears the stored choice', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    const SettingsStore store = SettingsStore();

    await store.save(const AppSettings(languageCode: 'hi'));
    await store.save(const AppSettings(themeMode: ThemeMode.light));
    final AppSettings restored = await store.load();

    expect(restored.languageCode, isNull);
    expect(restored.themeMode, ThemeMode.light);
  });

  test('an unknown stored theme name falls back to system, not a crash',
      () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'settings.themeMode': 'purple',
      'settings.languageCode': 'ta',
    });
    const SettingsStore store = SettingsStore();

    final AppSettings restored = await store.load();

    expect(restored.themeMode, ThemeMode.system);
    // A language we do not translate is kept, and the app falls back to English
    // in AppStrings.of rather than showing raw keys.
    expect(restored.languageCode, 'ta');
  });

  test('copyWith keeps the fields it is not given', () {
    const AppSettings base = AppSettings(
      languageCode: 'en',
      themeMode: ThemeMode.dark,
    );

    expect(base.copyWith(languageCode: 'hi').themeMode, ThemeMode.dark);
    expect(base.copyWith(clearLanguage: true).languageCode, isNull);
    expect(base.copyWith(themeMode: ThemeMode.light).languageCode, 'en');
  });

  test('equality is by value', () {
    expect(
      const AppSettings(languageCode: 'hi', themeMode: ThemeMode.light),
      const AppSettings(languageCode: 'hi', themeMode: ThemeMode.light),
    );
    expect(
      const AppSettings(languageCode: 'hi'),
      isNot(const AppSettings(languageCode: 'mr')),
    );
  });
}
