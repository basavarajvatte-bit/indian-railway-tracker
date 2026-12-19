import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/config/app_config.dart';
import '../repositories/journey_repository.dart';
import '../repositories/train_repository.dart';
import '../services/api_client.dart';
import '../services/notification_service.dart';
import '../services/pack_manager.dart';
import '../services/rail_data_provider.dart';
import '../services/remote_provider.dart';
import '../services/sample_provider.dart';
import '../services/unavailable_provider.dart';

/// The only network client in the app. It talks to our Worker and nothing else,
/// which is why no railway API key exists anywhere in this codebase.
final Provider<ApiClient> apiClientProvider = Provider<ApiClient>((Ref ref) {
  final ApiClient client = ApiClient();
  ref.onDispose(client.close);
  return client;
});

/// Journey reminders. Wrapped so a test can supply a fake, and so a refused
/// permission never throws at the UI.
final Provider<NotificationService> notificationServiceProvider =
    Provider<NotificationService>((Ref ref) => NotificationService());

/// Owns the offline timetable file.
final Provider<PackManager> packManagerProvider = Provider<PackManager>((
  Ref ref,
) {
  final PackManager manager = PackManager();
  ref.onDispose(manager.close);
  return manager;
});

/// The railway data source in use.
///
/// Order of preference:
///   1. our backend, when the build was given one with
///      `--dart-define=BACKEND_BASE_URL=...`
///   2. clearly labelled sample data, with `--dart-define=USE_SAMPLE_DATA=true`
///   3. nothing configured, which is the honest default
final Provider<RailDataProvider> railDataProviderProvider =
    Provider<RailDataProvider>((Ref ref) {
      if (AppConfig.hasBackend) {
        return RemoteRailDataProvider(ref.watch(apiClientProvider));
      }
      if (AppConfig.usingSampleData) {
        return SampleRailDataProvider();
      }
      return const UnavailableRailDataProvider();
    });

/// Search and timetables: offline, from the pack on the device.
final Provider<TrainRepository> trainRepositoryProvider =
    Provider<TrainRepository>((Ref ref) {
      return TrainRepository(ref.watch(packManagerProvider));
    });

final Provider<JourneyRepository> journeyRepositoryProvider =
    Provider<JourneyRepository>((Ref ref) {
      return JourneyRepository(ref.watch(railDataProviderProvider));
    });
