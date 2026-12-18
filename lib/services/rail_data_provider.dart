import '../core/errors/app_failure.dart';
import '../models/pnr_status.dart';
import '../models/train.dart';
import '../models/train_status.dart';

/// What a provider can actually deliver. A provider must declare these
/// honestly: a capability that is claimed but not delivered shows a broken
/// screen, which is worse than an honest empty state.
enum RailCapability {
  trainSearch,
  timetable,
  liveStatus,
  pnr,
  seatAvailability,
  stationBoard,
  coachPosition,
}

/// Raised when a feature has no authorised source. Screens turn this into an
/// explanation plus a link to the official channel — never into a guess.
class CapabilityNotSupported extends AppFailure {
  const CapabilityNotSupported(this.capability)
      : super('No authorised source is configured for ${capability.name}');

  final RailCapability capability;
}

/// The one seam between the app and railway data.
///
/// Adding a provider (RailCore, RailRadar, CRIS Pravah, or a future official
/// API) means writing one implementation of this interface. No screen changes.
abstract class RailDataProvider {
  const RailDataProvider();

  /// Human-readable name shown next to every value this provider returns.
  String get name;

  Set<RailCapability> get capabilities;

  bool supports(RailCapability capability) => capabilities.contains(capability);

  Future<List<Train>> searchTrains(String query);

  Future<TrainStatus> statusFor(String trainNumber);

  Future<PnrStatus> pnrFor(String pnr);
}
