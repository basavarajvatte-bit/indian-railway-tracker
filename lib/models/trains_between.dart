import 'train.dart';

/// One train that stops at both chosen stations, with the times that matter for
/// this journey.
class TrainsBetweenResult {
  const TrainsBetweenResult({
    required this.train,
    this.fromDeparture,
    this.toArrival,
    this.fromDay,
    this.toDay,
    this.durationMinutes,
    this.trainType,
  });

  final Train train;
  final String? fromDeparture;
  final String? toArrival;

  /// Day of the run, 1 for the departure day, so a train crossing midnight can
  /// be shown as "Day 2".
  final int? fromDay;
  final int? toDay;

  /// Time on the train for this segment, computed from the two times and the
  /// day numbers. Null when a time is missing.
  final int? durationMinutes;
  final String? trainType;

  bool get crossesMidnight =>
      fromDay != null && toDay != null && toDay! > fromDay!;

  /// "7h 40m", or null when the duration is unknown.
  String? get durationLabel {
    final int? minutes = durationMinutes;
    if (minutes == null || minutes <= 0) {
      return null;
    }
    final int hours = minutes ~/ 60;
    final int rest = minutes % 60;
    return rest == 0 ? '${hours}h' : '${hours}h ${rest}m';
  }

  /// Minutes between two clock times, allowing for a run that crosses midnight.
  static int? durationBetween({
    required String? fromDeparture,
    required String? toArrival,
    int? fromDay,
    int? toDay,
  }) {
    final int? from = _minutes(fromDeparture);
    final int? to = _minutes(toArrival);
    if (from == null || to == null) {
      return null;
    }
    int span = to - from;
    if (fromDay != null && toDay != null && toDay > fromDay) {
      span += (toDay - fromDay) * 24 * 60;
    } else if (span < 0) {
      // No day numbers: assume the obvious overnight run.
      span += 24 * 60;
    }
    return span > 0 ? span : null;
  }

  static int? _minutes(String? hhmm) {
    if (hhmm == null || hhmm.length < 5) {
      return null;
    }
    final List<String> parts = hhmm.split(':');
    if (parts.length < 2) {
      return null;
    }
    final int? hour = int.tryParse(parts[0]);
    final int? minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) {
      return null;
    }
    return hour * 60 + minute;
  }
}
