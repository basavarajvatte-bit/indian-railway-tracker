/// One station on a train's route, from the offline reference pack.
///
/// Every field is nullable except the station code and sequence: the source
/// file leaves arrival or departure blank at the origin and the terminus, and a
/// blank must stay blank rather than be filled with a plausible time.
class Stop {
  const Stop({
    required this.sequence,
    required this.stationCode,
    this.stationName,
    this.arrival,
    this.departure,
    this.distanceKm,
    this.haltMinutes,
    this.day,
  });

  final int sequence;
  final String stationCode;
  final String? stationName;

  /// `HH:mm`, 24-hour. Null at the origin.
  final String? arrival;

  /// `HH:mm`, 24-hour. Null at the terminus.
  final String? departure;
  final int? distanceKm;
  final int? haltMinutes;

  /// Day of the run, 1 for the departure day.
  final int? day;

  bool get isOrigin => sequence == 1;

  @override
  String toString() =>
      '$sequence $stationCode ${arrival ?? '--'} ${departure ?? '--'}';
}
