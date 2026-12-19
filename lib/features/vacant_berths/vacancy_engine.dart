import 'models.dart';

/// Turns a berth's bookings into the stretches where it is free, and finds ways
/// to travel from A to B using those stretches.
///
/// Pure functions: no network, no clock, no Flutter. Everything here is tested.
class VacancyEngine {
  const VacancyEngine._();

  /// The gaps between the bookings of one berth.
  ///
  /// The rule that matters: a gap is only a gap. Two vacancies separated by an
  /// occupied stretch are never merged into one, because the passenger would
  /// have nowhere to sit in the middle.
  ///
  /// If any booking's occupancy is unknown, the whole berth is reported unknown,
  /// never vacant: guessing here would put someone in an occupied berth.
  static List<VacantSegment> vacantSegments({
    required List<BerthBooking> bookings,
    required int stopCount,
    List<StopPoint>? stops,
  }) {
    if (stopCount < 2) {
      return const <VacantSegment>[];
    }
    final int last = stopCount - 1;
    if (bookings.any((BerthBooking b) => b.occupancy == Occupancy.unknown)) {
      return const <VacantSegment>[];
    }

    final List<BerthBooking> ordered = bookings
        .where((BerthBooking b) => b.to > b.from)
        .toList()
      ..sort((BerthBooking a, BerthBooking b) => a.from.compareTo(b.from));

    final List<VacantSegment> gaps = <VacantSegment>[];
    int cursor = 0;

    for (final BerthBooking booking in ordered) {
      final int start = booking.from.clamp(0, last);
      final int end = booking.to.clamp(0, last);
      if (start > cursor) {
        gaps.add(_segment(cursor, start, stops));
      }
      if (end > cursor) {
        cursor = end;
      }
    }
    if (cursor < last) {
      gaps.add(_segment(cursor, last, stops));
    }
    return gaps.where((VacantSegment s) => s.isUsable).toList(growable: false);
  }

  static VacantSegment _segment(int from, int to, List<StopPoint>? stops) {
    int? km;
    if (stops != null && to < stops.length && from < stops.length) {
      final int? a = stops[from].km;
      final int? b = stops[to].km;
      if (a != null && b != null && b >= a) {
        km = b - a;
      }
    }
    return VacantSegment(from: from, to: to, km: km);
  }

  /// Ways to travel from [from] to [to], fewest berth changes first.
  ///
  /// Only berths whose occupancy is known and vacant are used. A plan is only
  /// returned when its legs join up exactly, with no gap in the middle.
  static List<SeatPlan> planSeatHopping({
    required List<Berth> berths,
    required int from,
    required int to,
    int maxLegs = 3,
    int maxPlans = 5,
  }) {
    if (to <= from) {
      return const <SeatPlan>[];
    }

    // Every usable stretch that lies inside the requested journey.
    final List<_Edge> edges = <_Edge>[];
    for (final Berth berth in berths) {
      if (berth.state != Occupancy.vacant) {
        continue;
      }
      for (final VacantSegment segment in berth.segments) {
        final int start = segment.from < from ? from : segment.from;
        final int end = segment.to > to ? to : segment.to;
        if (end > start) {
          edges.add(_Edge(start, end, berth));
        }
      }
    }

    final List<List<_Edge>> found = <List<_Edge>>[];
    void walk(int position, List<_Edge> path) {
      if (found.length >= maxPlans * 4) {
        return;
      }
      if (position == to) {
        found.add(List<_Edge>.unmodifiable(path));
        return;
      }
      if (path.length >= maxLegs) {
        return;
      }
      for (final _Edge edge in edges) {
        if (edge.start != position) {
          continue;
        }
        walk(edge.end, <_Edge>[...path, edge]);
      }
    }

    walk(from, <_Edge>[]);

    final List<SeatPlan> plans = found
        .map(
          (List<_Edge> path) => SeatPlan(
            legs: path
                .map(
                  (_Edge e) =>
                      PlanLeg(berth: e.berth, from: e.start, to: e.end),
                )
                .toList(growable: false),
          ),
        )
        .toList();

    plans.sort((SeatPlan a, SeatPlan b) {
      final int byLegs = a.legs.length.compareTo(b.legs.length);
      if (byLegs != 0) {
        return byLegs;
      }
      final int byCoaches = a.coachChanges.compareTo(b.coachChanges);
      if (byCoaches != 0) {
        return byCoaches;
      }
      return a.legs.first.berth.number.compareTo(b.legs.first.berth.number);
    });

    // Drop duplicate plans (same berths in the same order).
    final Set<String> seen = <String>{};
    final List<SeatPlan> unique = <SeatPlan>[];
    for (final SeatPlan plan in plans) {
      final String key = plan.legs
          .map((PlanLeg l) => '${l.berth.label}:${l.from}-${l.to}')
          .join('|');
      if (seen.add(key)) {
        unique.add(plan);
      }
      if (unique.length >= maxPlans) {
        break;
      }
    }
    return unique;
  }

  /// True when a berth may be shown as vacant to a user at all.
  static bool isShowableAsVacant(Berth berth) =>
      berth.state == Occupancy.vacant && berth.segments.isNotEmpty;
}

class _Edge {
  const _Edge(this.start, this.end, this.berth);

  final int start;
  final int end;
  final Berth berth;
}
