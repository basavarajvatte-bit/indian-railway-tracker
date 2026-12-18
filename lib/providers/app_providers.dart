import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/config/app_config.dart';
import '../repositories/train_repository.dart';
import '../services/rail_data_provider.dart';
import '../services/sample_provider.dart';
import '../services/unavailable_provider.dart';

/// The railway data source in use.
///
/// Defaults to "nothing configured". A build may opt into sample data with
/// `--dart-define=USE_SAMPLE_DATA=true`; a real provider is added here once it
/// exists, and nowhere else.
final Provider<RailDataProvider> railDataProviderProvider =
    Provider<RailDataProvider>((Ref ref) {
  if (AppConfig.usingSampleData) {
    return SampleRailDataProvider();
  }
  return const UnavailableRailDataProvider();
});

final Provider<TrainRepository> trainRepositoryProvider =
    Provider<TrainRepository>((Ref ref) {
  return TrainRepository(ref.watch(railDataProviderProvider));
});

/// Null means "follow the device language".
final StateProvider<Locale?> localeProvider =
    StateProvider<Locale?>((Ref ref) => null);

final StateProvider<ThemeMode> themeModeProvider =
    StateProvider<ThemeMode>((Ref ref) => ThemeMode.system);
