import '../core/errors/app_failure.dart';
import '../models/pnr_status.dart';
import '../models/train.dart';
import '../models/train_status.dart';
import 'api_client.dart';
import 'rail_data_provider.dart';

/// The real provider: our Worker, which holds the railway API key.
///
/// Capabilities are declared from what the Worker actually implements. The
/// station board is absent on purpose: the upstream schema is not published, so
/// the Worker returns `adapter_not_implemented` rather than an empty board.
class RemoteRailDataProvider extends RailDataProvider {
  const RemoteRailDataProvider(this._api, {this.providerName = 'railradar'});

  final ApiClient _api;
  final String providerName;

  @override
  String get name => providerName;

  @override
  Set<RailCapability> get capabilities => const <RailCapability>{
        RailCapability.liveStatus,
        RailCapability.pnr,
      };

  @override
  Future<List<Train>> searchTrains(String query) async {
    // Train search reads the offline reference pack, which is Phase 3 work. It
    // is not a remote call, so it is not claimed here.
    throw CapabilityNotSupported(RailCapability.trainSearch);
  }

  @override
  Future<TrainStatus> statusFor(String trainNumber) async {
    if (!_api.isConfigured) {
      throw const DataUnavailableFailure(
        'Live status needs the backend, and this build has none configured.',
      );
    }
    final ApiResponse response = await _api.get('/v1/live/$trainNumber');
    return TrainStatus.fromJson(<String, dynamic>{
      ...response.data,
      'trainNumber': response.data['trainNumber'] ?? trainNumber,
      'meta': response.meta.toJson(),
    });
  }

  @override
  Future<PnrStatus> pnrFor(String pnr) async {
    if (!_api.isConfigured) {
      throw const DataUnavailableFailure(
        'PNR lookup needs the backend, and this build has none configured.',
      );
    }
    final ApiResponse response = await _api.post('/v1/pnr', <String, dynamic>{
      'pnr': pnr,
    });
    return PnrStatus.fromJson(<String, dynamic>{
      ...response.data,
      'pnr': response.data['pnr'] ?? pnr,
      'meta': response.meta.toJson(),
    });
  }
}
