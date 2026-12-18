import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/settings/app_settings.dart';
import 'providers/settings_controller.dart';
import 'services/settings_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Read the saved language and theme before the first frame, so the app does
  // not flash in English and then switch.
  const SettingsStore store = SettingsStore();
  final AppSettings settings = await store.load();

  runApp(
    ProviderScope(
      overrides: <Override>[
        settingsStoreProvider.overrideWithValue(store),
        initialSettingsProvider.overrideWithValue(settings),
        settingsControllerProvider.overrideWith(
          (Ref ref) => SettingsController(store, settings),
        ),
      ],
      child: const RailPathApp(),
    ),
  );
}
