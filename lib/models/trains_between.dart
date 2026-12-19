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
  });

  final Train train;
  final String? fromDeparture;
  final String? toArrival;

  /// Day of the run, 1 for the departure day, so a train crossing midnight can
  /// be shown as "Day 2".
  final int? fromDay;
  final int? toDay;

  bool get crossesMidnight =>
      fromDay != null && toDay != null && toDay! > fromDay!;
}
