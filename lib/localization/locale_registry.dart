import 'package:flutter/widgets.dart';

/// Every language the app supports. Adding one means adding a map in
/// [AppStrings] and a row here — nothing else.
class LocaleRegistry {
  const LocaleRegistry._();

  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('hi'),
    Locale('mr'),
  ];

  /// Language names written in their own script, for the language picker.
  static const Map<String, String> nativeNames = <String, String>{
    'en': 'English',
    'hi': 'हिन्दी',
    'mr': 'मराठी',
  };

  static Locale? byLanguageCode(String code) {
    for (final Locale locale in supportedLocales) {
      if (locale.languageCode == code) {
        return locale;
      }
    }
    return null;
  }
}
