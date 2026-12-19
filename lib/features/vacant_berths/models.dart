import 'package:flutter/foundation.dart';

/// One stop on the train's route, in order, with the distance from the origin.
@immutable
class StopPoint {
  const StopPoint({required this.code, this.name, this.km});

  final String code;
  final String? name;
  final int? km;
}

/// What the chart says about a berth over one stretch of the route.
enum Occupancy {
  vacant,
  occupied,

  /// The source did not say. Never treated as vacant.
  unknown,
}

/// One stretch a berth is booked for, as stop indices: from [from] up to, but
/// not including, [to].
@immutable
class BerthBooking {
  const BerthBooking({
    required this.from,
    required this.to,
    this.occupancy = Occupancy.occupied,
  });

  final int from;
  final int to;
  final Occupancy occupancy;
}

/// A stretch where a berth is free.
@immutable
class VacantSegment {
  const VacantSegment({required this.from, required this.to, this.km});

  final int from;
  final int to;
  final int? km;

  bool get isUsable => to > from;
}

@immutable
class Berth {
  const Berth({
    required this.coach,
    required this.number,
    required this.type,
    required this.state,
    this.segments = const <VacantSegment>[],
  });

  final String coach;
  final int number;

  /// LB, MB, UB, SL, SU, SEAT and so on, as the chart reports it.
  final String type;
  final Occupancy state;
  final List<VacantSegment> segments;

  String get label => '$coach/$number $type';
}

/// One leg of a plan: sit on this berth between these two stops.
@immutable
class PlanLeg {
  const PlanLeg({required this.berth, required this.from, required this.to});

  final Berth berth;
  final int from;
  final int to;
}

/// A way to travel from A to B, possibly changing berths.
@immutable
class SeatPlan {
  const SeatPlan({required this.legs});

  final List<PlanLeg> legs;

  int get changes => legs.length - 1;

  /// How many different coaches the plan touches. Moving inside one coach is
  /// easier with luggage, so fewer is better.
  int get coachChanges {
    final Set<String> coaches = legs.map((PlanLeg l) => l.berth.coach).toSet();
    return coaches.length - 1;
  }

  bool get isDirect => legs.length == 1;
}
