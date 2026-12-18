import '../core/errors/app_failure.dart';
import '../models/train.dart';
import '../services/rail_data_provider.dart';

/// Domain-level access to train reference data. Screens talk to this, never to
/// a provider directly, so caching and offline behaviour have one home.
class TrainRepository {
  const TrainRepository(this._provider);

  final RailDataProvider _provider;

  bool get canSearch => _provider.supports(RailCapability.trainSearch);

  String get sourceName => _provider.name;

  Future<List<Train>> search(String query) async {
    if (!canSearch) {
      throw const CapabilityNotSupported(RailCapability.trainSearch);
    }
    try {
      return await _provider.searchTrains(query);
    } on AppFailure {
      rethrow;
    } catch (error) {
      throw ServerFailure('Train search failed: $error');
    }
  }
}
