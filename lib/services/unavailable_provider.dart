import '../models/pnr_status.dart';
import '../models/train.dart';
import '../models/train_status.dart';
import 'rail_data_provider.dart';

/// The default provider: nothing is configured, so nothing is claimed.
///
/// This is not a stub to be replaced later by mock data — it is the correct
/// state of the app until an authorised source exists.
class UnavailableRailDataProvider extends RailDataProvider {
  const UnavailableRailDataProvider();

  @override
  String get name => 'none';

  @override
  Set<RailCapability> get capabilities => const <RailCapability>{};

  @override
  Future<List<Train>> searchTrains(String query) async =>
      throw const CapabilityNotSupported(RailCapability.trainSearch);

  @override
  Future<TrainStatus> statusFor(String trainNumber) async =>
      throw const CapabilityNotSupported(RailCapability.liveStatus);

  @override
  Future<PnrStatus> pnrFor(String pnr) async =>
      throw const CapabilityNotSupported(RailCapability.pnr);
}
