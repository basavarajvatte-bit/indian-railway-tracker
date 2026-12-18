import 'data_meta.dart';

/// Where a train is, as reported by an authorised source.
///
/// There is no constructor that omits [DataMeta]: a position can never be shown
/// without saying who reported it and when.
class TrainStatus {
  TrainStatus({
    required this.trainNumber,
    required this.meta,
    this.trainName,
    this.currentStationCode,
    this.nextStationCode,
    this.delayMinutes = 0,
    this.progress = 0,
    this.expectedArrival,
  })  : assert(
          meta.kind != DataKind.unavailable ||
              (currentStationCode == null && nextStationCode == null),
          'unavailable status must not carry a station',
        ),
        assert(progress >= 0 && progress <= 1, 'progress must be a fraction');

  final String trainNumber;
  final String? trainName;
  final String? currentStationCode;
  final String? nextStationCode;
  final int delayMinutes;

  /// 0..1 along the route, from the provider's own distance figures. Never a GPS
  /// track unless the source says so.
  final double progress;
  final DateTime? expectedArrival;
  final DataMeta meta;

  bool get isAvailable => meta.kind != DataKind.unavailable;

  /// True when the source answered from a timetable rather than a report.
  bool get isTimetableOnly => meta.kind == DataKind.scheduled;

  factory TrainStatus.unavailable(String trainNumber) => TrainStatus(
        trainNumber: trainNumber,
        meta: DataMeta.unavailable(),
      );

  factory TrainStatus.fromJson(Map<String, dynamic> json) => TrainStatus(
        trainNumber: json['trainNumber'] as String? ?? '',
        trainName: json['trainName'] as String?,
        currentStationCode: json['currentStationCode'] as String?,
        nextStationCode: json['nextStationCode'] as String?,
        delayMinutes: (json['delayMinutes'] as num?)?.toInt() ?? 0,
        progress: (json['progress'] as num?)?.toDouble() ?? 0,
        expectedArrival:
            DateTime.tryParse(json['expectedArrival'] as String? ?? ''),
        meta: DataMeta.fromJson(
          json['meta'] is Map<String, dynamic>
              ? json['meta'] as Map<String, dynamic>
              : <String, dynamic>{},
        ),
      );
}
