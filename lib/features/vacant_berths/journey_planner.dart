import 'models.dart';

/// One stop of the run, with the day it falls on (1 = the day the train leaves
/// its origin).
class StopTime {
  const StopTime({
    required this.code,
    required this.day,
    this.arrival,
    this.departure,
    this.km,
    this.lat,
    this.lng,
  });

  final String code;
  final int day;
  final String? arrival;
  final String? departure;
  final int? km;

  /// Coordinates, only when the schedule actually gave them. Null otherwise:
  /// the offline pack has no coordinates and nothing is guessed.
  final double? lat;
  final double? lng;

  /// Minutes since midnight of this stop's own day.
  int get minutesOfDay => _minutes(arrival ?? departure ?? '00:00') ?? 0;

  /// Minutes since the train left its origin, so a two-day run compares
  /// correctly.
  int get absoluteMinutes => (day - 1) * 24 * 60 + minutesOfDay;

  static int? _minutes(String hhmm) {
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

enum BlockKind { sit, stand }

/// One part of a plan: sit on this berth between these stops, or stand.
class PlanBlock {
  const PlanBlock({
    required this.kind,
    required this.from,
    required this.to,
    this.berth,
  });

  final BlockKind kind;
  final int from;
  final int to;
  final Berth? berth;

  bool get isSit => kind == BlockKind.sit;
}

/// One complete way to travel, from boarding to destination.
class JourneyPlan {
  const JourneyPlan({
    required this.blocks,
    required this.standingMinutes,
    required this.sittingMinutes,
    required this.berthChanges,
    required this.coachChanges,
    required this.label,
  });

  final List<PlanBlock> blocks;
  final int standingMinutes;
  final int sittingMinutes;
  final int berthChanges;
  final int coachChanges;
  final String label;

  bool get isDirect => blocks.where((PlanBlock b) => b.isSit).length == 1;

  bool get hasAnySeat => sittingMinutes > 0;

  int get totalMinutes => standingMinutes + sittingMinutes;
}

class PlanError implements Exception {
  const PlanError(this.message);

  final String message;

  @override
  String toString() => 'PlanError: $message';
}

/// Works out, from the chart, where the passenger can sit and where they must
/// stand, for a journey that is only part of the train's route.
///
/// Pure logic: no network, no clock, no Flutter. Weighted dynamic programming,
/// O(segments × berths) per plan, so it stays fast on a phone with a large chart.
class JourneyPlanner {
  const JourneyPlanner._();

  /// Standing is the thing people want to avoid, so it costs the most per minute.
  static const double standingPerMinute = 1.0;
  static const double berthChangeCost = 45;
  static const double coachChangeCost = 90;

  /// A middle or upper berth is legal to sit on but worse than a lower one.
  static const Map<String, double> berthTypePenalty = <String, double>{
    'LB': 0,
    'SL': 0,
    'SEAT': 0,
    'CC': 0,
    'MB': 12,
    'UB': 18,
    'SU': 15,
  };

  static const List<String> planLabels = <String>[
    'Sabse kam khade rehna',
    'Sabse kam seat badalna',
    'Ek hi coach me',
  ];

  /// The three plans, best first for each idea of "best".
  static List<JourneyPlan> plans({
    required List<StopTime> stops,
    required int boarding,
    required int destination,
    required List<Berth> berths,
  }) {
    _validate(stops, boarding, destination);

    final List<JourneyPlan> out = <JourneyPlan>[];
    const List<List<double>> weights = <List<double>>[
      <double>[1.0, 45, 90], // least standing
      <double>[0.35, 160, 240], // least berth changing
      <double>[0.5, 80, 600], // one coach as far as possible
    ];
    for (int i = 0; i < weights.length; i++) {
      final JourneyPlan? plan = _solve(
        stops: stops,
        boarding: boarding,
        destination: destination,
        berths: berths,
        standingWeight: weights[i][0],
        changeWeight: weights[i][1],
        coachWeight: weights[i][2],
        label: planLabels[i],
      );
      if (plan != null && !out.any((JourneyPlan p) => _same(p, plan))) {
        out.add(plan);
      }
    }
    return out;
  }

  static bool _same(JourneyPlan a, JourneyPlan b) {
    if (a.blocks.length != b.blocks.length) {
      return false;
    }
    for (int i = 0; i < a.blocks.length; i++) {
      if (a.blocks[i].kind != b.blocks[i].kind ||
          a.blocks[i].from != b.blocks[i].from ||
          a.blocks[i].berth?.label != b.blocks[i].berth?.label) {
        return false;
      }
    }
    return true;
  }

  static void _validate(List<StopTime> stops, int boarding, int destination) {
    if (stops.length < 2) {
      throw const PlanError('Is train ke raste me station nahi hain.');
    }
    if (boarding < 0 || destination >= stops.length) {
      throw const PlanError('Station is train ke raste me nahi hai.');
    }
    if (boarding >= destination) {
      throw const PlanError(
        'Chadhne wala station utarne wale station se pehle hona chahiye.',
      );
    }
  }

  static JourneyPlan? _solve({
    required List<StopTime> stops,
    required int boarding,
    required int destination,
    required List<Berth> berths,
    required double standingWeight,
    required double changeWeight,
    required double coachWeight,
    required String label,
  }) {
    final int segmentCount = destination - boarding;
    if (segmentCount <= 0) {
      return null;
    }

    // Berths that may be used at all, and which segments each one covers.
    final List<Berth> usable = <Berth>[];
    for (final Berth berth in berths) {
      if (berth.state == Occupancy.vacant && berth.segments.isNotEmpty) {
        usable.add(berth);
      }
    }
    final int standId = usable.length;

    final List<List<int>> covers = List<List<int>>.generate(usable.length, (
      int index,
    ) {
      final Berth berth = usable[index];
      final List<int> segments = <int>[];
      for (int i = 0; i < segmentCount; i++) {
        final int from = boarding + i;
        if (berth.segments.any(
          (VacantSegment s) => s.from <= from && s.to >= from + 1,
        )) {
          segments.add(i);
        }
      }
      return segments;
    });

    final List<int> segmentMinutes = List<int>.generate(
      segmentCount,
      (int i) => _minutesBetween(stops[boarding + i], stops[boarding + i + 1]),
    );

    // costs[id] = best cost of arriving at this segment's end on that state.
    List<double> costs = List<double>.filled(standId + 1, double.infinity);
    final List<List<int>> parents = List<List<int>>.generate(
      standId + 1,
      (int _) => List<int>.filled(segmentCount, -1),
    );

    // Start: before the first segment the passenger is standing at boarding.
    costs[standId] = 0;

    for (int segment = 0; segment < segmentCount; segment++) {
      final List<double> next = List<double>.filled(
        standId + 1,
        double.infinity,
      );
      final List<int> nextParent = List<int>.filled(standId + 1, -1);

      double bestAny = double.infinity;
      int bestAnyId = -1;
      final Map<String, double> bestCoach = <String, double>{};
      final Map<String, int> bestCoachId = <String, int>{};

      for (int id = 0; id <= standId; id++) {
        if (!costs[id].isFinite) {
          continue;
        }
        if (costs[id] < bestAny) {
          bestAny = costs[id];
          bestAnyId = id;
        }
        if (id != standId) {
          final String coach = usable[id].coach;
          final double? current = bestCoach[coach];
          if (current == null || costs[id] < current) {
            bestCoach[coach] = costs[id];
            bestCoachId[coach] = id;
          }
        }
      }
      if (bestAnyId < 0) {
        break;
      }

      // Standing through this segment.
      final double standCost =
          bestAny + segmentMinutes[segment] * standingWeight;
      if (standCost < next[standId]) {
        next[standId] = standCost;
        nextParent[standId] = bestAnyId;
      }

      // Sitting on any berth that covers this segment.
      for (int id = 0; id < standId; id++) {
        if (!covers[id].contains(segment)) {
          continue;
        }
        final Berth berth = usable[id];
        final double sitPenalty = berthTypePenalty[berth.type] ?? 10;

        double best = double.infinity;
        int parent = -1;

        // Staying on the same berth costs nothing extra.
        if (costs[id].isFinite) {
          best = costs[id];
          parent = id;
        }
        // Moving within the same coach.
        final double? sameCoach = bestCoach[berth.coach];
        if (sameCoach != null && sameCoach + changeWeight < best) {
          best = sameCoach + changeWeight;
          parent = bestCoachId[berth.coach] ?? id;
        }
        // Moving from anywhere, paying the coach change as well.
        final double fromAny = bestAny + changeWeight + coachWeight;
        if (fromAny < best) {
          best = fromAny;
          parent = bestAnyId;
        }

        if (parent >= 0) {
          final double total = best + sitPenalty;
          if (total < next[id]) {
            next[id] = total;
            nextParent[id] = parent;
          }
        }
      }

      for (int id = 0; id <= standId; id++) {
        if (next[id].isFinite) {
          parents[id][segment] = nextParent[id];
        }
      }
      costs = next;
    }

    // Walk back from the cheapest final state.
    int bestFinal = -1;
    double bestCost = double.infinity;
    for (int id = 0; id <= standId; id++) {
      if (costs[id] < bestCost) {
        bestCost = costs[id];
        bestFinal = id;
      }
    }
    if (bestFinal < 0 || !bestCost.isFinite) {
      return null;
    }

    final List<PlanBlock> blocks = <PlanBlock>[];
    int state = bestFinal;
    for (int segment = segmentCount - 1; segment >= 0; segment--) {
      final int from = boarding + segment;
      final int to = from + 1;
      blocks.add(
        state == standId
            ? PlanBlock(kind: BlockKind.stand, from: from, to: to)
            : PlanBlock(
                kind: BlockKind.sit,
                from: from,
                to: to,
                berth: usable[state],
              ),
      );
      state = parents[state][segment];
      if (state < 0) {
        break;
      }
    }
    final List<PlanBlock> ordered = blocks.reversed.toList(growable: false);
    final List<PlanBlock> merged = _merge(ordered);
    if (merged.isEmpty) {
      return null;
    }

    int standing = 0;
    int sitting = 0;
    int berthChanges = 0;
    final Set<String> coaches = <String>{};
    String? lastBerth;
    for (final PlanBlock block in merged) {
      final int minutes = _minutesBetween(stops[block.from], stops[block.to]);
      if (block.isSit && block.berth != null) {
        sitting += minutes;
        coaches.add(block.berth!.coach);
        if (lastBerth != null && lastBerth != block.berth!.label) {
          berthChanges++;
        }
        lastBerth = block.berth!.label;
      } else {
        standing += minutes;
      }
    }

    return JourneyPlan(
      blocks: merged,
      standingMinutes: standing,
      sittingMinutes: sitting,
      berthChanges: berthChanges,
      coachChanges: coaches.length > 1 ? coaches.length - 1 : 0,
      label: label,
    );
  }

  /// Joins neighbouring blocks of the same kind so the plan reads as steps.
  static List<PlanBlock> _merge(List<PlanBlock> blocks) {
    final List<PlanBlock> out = <PlanBlock>[];
    for (final PlanBlock block in blocks) {
      if (out.isNotEmpty &&
          out.last.kind == block.kind &&
          out.last.to == block.from &&
          out.last.berth?.label == block.berth?.label) {
        out[out.length - 1] = PlanBlock(
          kind: block.kind,
          from: out.last.from,
          to: block.to,
          berth: block.berth ?? out.last.berth,
        );
      } else {
        out.add(block);
      }
    }
    return out;
  }

  static int _minutesBetween(StopTime from, StopTime to) {
    final int minutes = to.absoluteMinutes - from.absoluteMinutes;
    if (minutes > 0) {
      return minutes;
    }
    // Times missing: fall back to distance, and say nothing false about time.
    final int? a = from.km;
    final int? b = to.km;
    if (a != null && b != null && b > a) {
      return ((b - a) / 60 * 60).round(); // 60 km/h as a stated fallback
    }
    return 0;
  }

  /// The date the train left its origin, which is what a chart is keyed on.
  static DateTime originDate({
    required DateTime boardingDate,
    required int boardingDay,
  }) {
    return DateTime(
      boardingDate.year,
      boardingDate.month,
      boardingDate.day,
    ).subtract(Duration(days: boardingDay - 1));
  }
}
