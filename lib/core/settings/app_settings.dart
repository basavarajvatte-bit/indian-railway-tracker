import 'package:flutter/material.dart';

/// Everything the user can choose, in one immutable object so it can be saved
/// and restored as a unit.
@immutable
class AppSettings {
  const AppSettings({this.languageCode, this.themeMode = ThemeMode.system});

  /// Null means "follow the device language".
  final String? languageCode;
  final ThemeMode themeMode;

  Locale? get locale => languageCode == null ? null : Locale(languageCode!);

  AppSettings copyWith({
    String? languageCode,
    bool clearLanguage = false,
    ThemeMode? themeMode,
  }) {
    return AppSettings(
      languageCode: clearLanguage ? null : (languageCode ?? this.languageCode),
      themeMode: themeMode ?? this.themeMode,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AppSettings &&
      other.languageCode == languageCode &&
      other.themeMode == themeMode;

  @override
  int get hashCode => Object.hash(languageCode, themeMode);
}
