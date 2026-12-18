import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/localization/app_strings.dart';
import 'package:railpath/localization/locale_registry.dart';

void main() {
  test('every supported language has a translation map', () {
    for (final locale in LocaleRegistry.supportedLocales) {
      expect(
        AppStrings.translations.containsKey(locale.languageCode),
        isTrue,
        reason: 'missing translations for ${locale.languageCode}',
      );
    }
  });

  test('every language has exactly the English keys', () {
    final Set<String> englishKeys = AppStrings.translations['en']!.keys.toSet();
    for (final MapEntry<String, Map<String, String>> entry
        in AppStrings.translations.entries) {
      expect(
        entry.value.keys.toSet(),
        englishKeys,
        reason: 'key mismatch in ${entry.key}',
      );
    }
  });

  test('no translation is empty or still English-only whitespace', () {
    for (final MapEntry<String, Map<String, String>> entry
        in AppStrings.translations.entries) {
      entry.value.forEach((String key, String value) {
        expect(
          value.trim(),
          isNotEmpty,
          reason: 'empty value for $key in ${entry.key}',
        );
      });
    }
  });
}
