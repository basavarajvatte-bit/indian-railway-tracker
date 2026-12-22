import 'berth_parser.dart';
import 'journey_planner.dart';
import 'seat_plan_text.dart';

/// A berth that is free from a station onwards, cut at the user's destination.
class StationBerth {
  const StationBerth({
    required this.coachName,
    required this.berthNo,
    required this.typeName,
    required this.fromCode,
    required this.toCode,
    required this.minutes,
    required this.km,
    required this.quota,
    required this.wholeJourney,
    required this.stationCount,
  });

  final String coachName;
  final int berthNo;
  final String typeName;
  final String fromCode;
  final String toCode;
  final int? minutes;
  final int? km;
  final String quota;

  /// True when it stays free all the way to the user's destination.
  final bool wholeJourney;

  /// How many legs it covers, used when the time and the distance are unknown.
  final int stationCount;
}

/// For each halt station between the boarding point and the destination, the
/// berths that are free from there. Only read coaches count; a skipped coach is
/// never listed.
Map<String, List<StationBerth>> stationVacancies({
  required List<StopTime> stops,
  required String fromCode,
  required String toCode,
  required List<CoachVacancies> vacancies,
}) {
  final int from = stops.indexWhere((StopTime s) => s.code == fromCode);
  final int to = stops.indexWhere((StopTime s) => s.code == toCode);
  if (from < 0 || to < 0 || to <= from) {
    return const <String, List<StationBerth>>{};
  }

  // One index map, built once, instead of searching the list in the loop.
  final Map<String, int> indexOf = <String, int>{
    for (int i = 0; i < stops.length; i++) stops[i].code: i,
  };
  final Map<String, List<StationBerth>> out = <String, List<StationBerth>>{};
  for (int i = from; i < to; i++) {
    final String here = stops[i].code;
    final List<StationBerth> list = <StationBerth>[];
    for (final CoachVacancies coach in vacancies) {
      for (final BerthRow row in coach.rows) {
        for (final VacantSegment segment in row.segments) {
          final int sFrom = indexOf[segment.from] ?? -1;
          final int sTo = indexOf[segment.to] ?? -1;
          if (sFrom < 0 || sTo < 0 || sTo <= sFrom) {
            continue;
          }
          if (!(sFrom <= i && i < sTo)) {
            continue;
          }
          // Cut at the user's destination.
          final int end = sTo < to ? sTo : to;
          if (end <= i) {
            continue;
          }
          list.add(
            StationBerth(
              coachName: coach.coachName,
              berthNo: row.berth.berthNo,
              typeName: row.berth.typeName,
              fromCode: here,
              toCode: stops[end].code,
              minutes: legMinutes(stops[i], stops[end]),
              km: kmBetween(stops[i], stops[end]),
              stationCount: end - i,
              quota: segment.quota,
              wholeJourney: end == to,
            ),
          );
        }
      }
    }
    // Whole journey first, then the longest stretch first.
    list.sort(_byLongestStretch);
    if (list.isNotEmpty) {
      out[here] = list;
    }
  }
  return out;
}

/// Whole journey first, then the longest stretch. A missing time is never
/// treated as zero: it falls back to the distance, then to the station count.
int _byLongestStretch(StationBerth a, StationBerth b) {
  if (a.wholeJourney != b.wholeJourney) {
    return a.wholeJourney ? -1 : 1;
  }
  final int byMinutes = _compareNullableDesc(a.minutes, b.minutes);
  if (byMinutes != 0) {
    return byMinutes;
  }
  final int byKm = _compareNullableDesc(a.km, b.km);
  if (byKm != 0) {
    return byKm;
  }
  return b.stationCount.compareTo(a.stationCount);
}

/// Descending, with a known value always ahead of an unknown one.
int _compareNullableDesc(int? a, int? b) {
  if (a == null && b == null) {
    return 0;
  }
  if (a == null) {
    return 1;
  }
  if (b == null) {
    return -1;
  }
  return b.compareTo(a);
}
