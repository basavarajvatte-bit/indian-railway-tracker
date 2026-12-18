import '../models/pnr_status.dart';
import '../models/train_status.dart';
import '../services/rail_data_provider.dart';

/// Live status and PNR, behind one seam so the screens never touch a provider.
class JourneyRepository {
  const JourneyRepository(this._provider);

  final RailDataProvider _provider;

  bool get canCheckLive => _provider.supports(RailCapability.liveStatus);

  bool get canCheckPnr => _provider.supports(RailCapability.pnr);

  Future<TrainStatus> statusFor(String trainNumber) async {
    if (!canCheckLive) {
      throw CapabilityNotSupported(RailCapability.liveStatus);
    }
    return _provider.statusFor(trainNumber);
  }

  Future<PnrStatus> pnrFor(String pnr) async {
    if (!canCheckPnr) {
      throw CapabilityNotSupported(RailCapability.pnr);
    }
    return _provider.pnrFor(pnr);
  }
}
