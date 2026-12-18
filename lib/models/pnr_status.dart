import 'data_meta.dart';

class PnrPassenger {
  const PnrPassenger({
    required this.index,
    required this.bookingStatus,
    required this.currentStatus,
    this.coach,
    this.berth,
  });

  final int index;
  final String bookingStatus;
  final String currentStatus;
  final String? coach;
  final String? berth;
}

/// PNR result. Deliberately holds no name, age or gender, and is never cached,
/// logged or written to disk.
class PnrStatus {
  const PnrStatus({
    required this.pnr,
    required this.trainNumber,
    required this.meta,
    required this.passengers,
    this.chartPrepared = false,
  });

  final String pnr;
  final String trainNumber;
  final bool chartPrepared;
  final List<PnrPassenger> passengers;
  final DataMeta meta;

  /// Redacted form, safe for a log line or a crash report.
  String get redactedPnr => '${pnr.length >= 4 ? pnr.substring(0, 2) : ''}****';

  @override
  String toString() => 'PnrStatus($redactedPnr, $trainNumber)';
}
