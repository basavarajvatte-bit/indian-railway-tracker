import 'berth_parser.dart';
import 'journey_planner.dart';
import 'seat_plan_text.dart';

/// One passenger's plan.
class PassengerPlan {
  const PassengerPlan({
    required this.label,
    required this.steps,
    required this.standingMinutes,
    required this.sittingMinutes,
  });

  final String label;
  final List<PlanStep> steps;
  final int standingMinutes;
  final int sittingMinutes;

  bool get seated => steps.any((PlanStep s) => s.isSitting);
}

/// The whole group.
class GroupPlan {
  const GroupPlan({
    required this.passengers,
    required this.totalStandingMinutes,
    required this.note,
  });

  final List<PassengerPlan> passengers;
  final int totalStandingMinutes;
  final String note;

  int get seatedCount => passengers.where((PassengerPlan p) => p.seated).length;
}

/// A berth stretch that is already taken by someone else.
class Reserved {
  const Reserved(this.coachName, this.berthNo, this.fromIndex, this.toIndex);

  final String coachName;
  final int berthNo;

  /// Station indices on the stops list, so a half used berth blocks only the
  /// part that was actually taken.
  final int fromIndex;
  final int toIndex;

  bool covers(int index) => fromIndex <= index && index < toIndex;

  @override
  bool operator ==(Object other) =>
      other is Reserved &&
      other.coachName == coachName &&
      other.berthNo == berthNo &&
      other.fromIndex == fromIndex &&
      other.toIndex == toIndex;

  @override
  int get hashCode => Object.hash(coachName, berthNo, fromIndex, toIndex);
}

/// Plans for [count] passengers over the same journey.
///
/// One berth stretch goes to one passenger only. With up to four passengers
/// every order is tried and the one with the least standing time wins; beyond
/// that the passengers who stand longest alone go first.
GroupPlan planForPassengers({
  required List<StopTime> stops,
  required String fromCode,
  required String toCode,
  required List<CoachVacancies> vacancies,
  required int count,
  bool sitTogether = true,
}) {
  final int n = count.clamp(1, 6);
  final int from = stops.indexWhere((StopTime s) => s.code == fromCode);
  final int to = stops.indexWhere((StopTime s) => s.code == toCode);
  if (from < 0 || to < 0 || to <= from) {
    return const GroupPlan(
      passengers: <PassengerPlan>[],
      totalStandingMinutes: 0,
      note: 'Route nahi mila.',
    );
  }

  List<int> order;
  if (n <= 4) {
    order = _bestOrder(
      stops: stops,
      from: from,
      to: to,
      vacancies: vacancies,
      count: n,
      sitTogether: sitTogether,
    );
  } else {
    // Too many orders to try: whoever stands longest alone goes first.
    final List<({int index, int standing})> solo =
        <({int index, int standing})>[];
    for (int i = 0; i < n; i++) {
      final PassengerPlan p = _planOne(
        stops: stops,
        from: from,
        to: to,
        vacancies: vacancies,
        reserved: const <Reserved>{},
        label: 'P${i + 1}',
      );
      solo.add((index: i, standing: p.standingMinutes));
    }
    solo.sort((a, b) => b.standing.compareTo(a.standing));
    order = solo.map((s) => s.index).toList(growable: false);
  }

  final List<PassengerPlan> plans = List<PassengerPlan>.filled(
    n,
    const PassengerPlan(
      label: '',
      steps: <PlanStep>[],
      standingMinutes: 0,
      sittingMinutes: 0,
    ),
  );
  final Set<Reserved> reserved = <Reserved>{};
  for (final int index in order) {
    final PassengerPlan plan = _planOne(
      stops: stops,
      from: from,
      to: to,
      vacancies: vacancies,
      reserved: reserved,
      label: 'P${index + 1}',
    );
    plans[index] = plan;
    for (final PlanStep step in plan.steps) {
      if (step.isSitting) {
        reserved.add(
          Reserved(
            step.coachName!,
            step.berthNo!,
            stops.indexWhere((StopTime s) => s.code == step.from),
            stops.indexWhere((StopTime s) => s.code == step.to),
          ),
        );
      }
    }
  }

  final int totalStanding = plans.fold(
    0,
    (int sum, PassengerPlan p) => sum + p.standingMinutes,
  );
  final int seated = plans.where((PassengerPlan p) => p.seated).length;
  return GroupPlan(
    passengers: plans,
    totalStandingMinutes: totalStanding,
    note: seated == n
        ? 'Sabko seat mili.'
        : '$seated of $n ko seat mili, baaki khade rahenge.',
  );
}

List<int> _bestOrder({
  required List<StopTime> stops,
  required int from,
  required int to,
  required List<CoachVacancies> vacancies,
  required int count,
  required bool sitTogether,
}) {
  List<int> best = List<int>.generate(count, (int i) => i);
  int bestStanding = 1 << 30;
  for (final List<int> order in _permutations(best)) {
    final Set<Reserved> reserved = <Reserved>{};
    int standing = 0;
    String? firstCoach;
    int coachChanges = 0;
    for (final int index in order) {
      final PassengerPlan plan = _planOne(
        stops: stops,
        from: from,
        to: to,
        vacancies: vacancies,
        reserved: reserved,
        label: 'P${index + 1}',
      );
      standing += plan.standingMinutes;
      for (final PlanStep step in plan.steps) {
        if (!step.isSitting) {
          continue;
        }
        reserved.add(
          Reserved(
            step.coachName!,
            step.berthNo!,
            stops.indexWhere((StopTime s) => s.code == step.from),
            stops.indexWhere((StopTime s) => s.code == step.to),
          ),
        );
        if (firstCoach == null) {
          firstCoach = step.coachName;
        } else if (sitTogether && step.coachName != firstCoach) {
          coachChanges++;
        }
      }
    }
    final int score = standing * 1000 + coachChanges;
    if (score < bestStanding) {
      bestStanding = score;
      best = order;
    }
  }
  return best;
}

Iterable<List<int>> _permutations(List<int> items) sync* {
  if (items.length <= 1) {
    yield List<int>.of(items);
    return;
  }
  for (int i = 0; i < items.length; i++) {
    final List<int> rest = List<int>.of(items)..removeAt(i);
    for (final List<int> tail in _permutations(rest)) {
      yield <int>[items[i], ...tail];
    }
  }
}

PassengerPlan _planOne({
  required List<StopTime> stops,
  required int from,
  required int to,
  required List<CoachVacancies> vacancies,
  required Set<Reserved> reserved,
  required String label,
}) {
  final List<PlanStep> steps = <PlanStep>[];
  int i = from;
  BerthRow? previous;
  while (i < to) {
    BerthRow? best;
    int bestEnd = i;
    for (final CoachVacancies coach in vacancies) {
      for (final BerthRow row in coach.rows) {
        for (final VacantSegment segment in row.segments) {
          final int sFrom = stops.indexWhere(
            (StopTime s) => s.code == segment.from,
          );
          final int sTo = stops.indexWhere(
            (StopTime s) => s.code == segment.to,
          );
          if (sFrom < 0 || sTo < 0 || sTo <= sFrom) {
            continue;
          }
          if (!(sFrom <= i && i < sTo)) {
            continue;
          }
          // How far this berth can be used from here: until its own segment
          // ends, or until a part already taken by someone else starts.
          int end = sTo;
          bool blocked = false;
          for (final Reserved r in reserved) {
            if (r.coachName != row.coachName ||
                r.berthNo != row.berth.berthNo) {
              continue;
            }
            if (r.covers(i)) {
              blocked = true;
              break;
            }
            if (r.fromIndex > i && r.fromIndex < end) {
              end = r.fromIndex;
            }
          }
          if (blocked || end <= i) {
            continue;
          }
          if (end > bestEnd) {
            bestEnd = end;
            best = row;
          } else if (end == bestEnd && previous != null && row == previous) {
            best = row;
          }
        }
      }
    }
    if (best == null) {
      final int j = i + 1;
      steps.add(
        PlanStep(
          from: stops[i].code,
          to: stops[j].code,
          minutes: legMinutes(stops[i], stops[j]),
          km: kmBetween(stops[i], stops[j]),
        ),
      );
      i = j;
      continue;
    }
    final VacantSegment segment = best.segments.firstWhere((VacantSegment s) {
      final int sFrom = stops.indexWhere((StopTime x) => x.code == s.from);
      return sFrom <= i;
    }, orElse: () => best!.segments.first);
    steps.add(
      PlanStep(
        from: stops[i].code,
        to: stops[bestEnd].code,
        minutes: legMinutes(stops[i], stops[bestEnd]),
        km: kmBetween(stops[i], stops[bestEnd]),
        coachName: best.coachName,
        berthNo: best.berth.berthNo,
        typeName: best.berth.typeName,
        quota: segment.quota,
      ),
    );
    previous = best;
    i = bestEnd;
  }

  int sitting = 0;
  int standing = 0;
  for (final PlanStep step in steps) {
    if (step.isSitting) {
      sitting += step.minutes ?? 0;
    } else {
      standing += step.minutes ?? 0;
    }
  }
  return PassengerPlan(
    label: label,
    steps: steps,
    standingMinutes: standing,
    sittingMinutes: sitting,
  );
}
