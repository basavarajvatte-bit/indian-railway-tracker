import 'berth_parser.dart';
import 'journey_planner.dart';

/// The note that must appear with every plan, word for word.
const String kPlanDisclaimer =
    'Ye sirf chart ke hisab se andaza hai, chart badalta rehta hai. '
    'Is app se ticket book nahi hota. Berth tabhi use karo jab uska valid '
    'ticket ho ya TTE ne diya ho. Bina valid ticket safar karna jurm hai.';

/// Builds the Hinglish seat plan from the berths that were actually read.
///
/// Rules: sit where a berth is free for the longest stretch, stand only when no
/// read coach has a free berth on that stretch. A coach that was not read is
/// never called free, and is mentioned as a gap.
String seatPlanText({
  required List<String> route,
  required String fromCode,
  required String toCode,
  required List<CoachVacancies> vacancies,
  required String Function(String code) label,
  int missingCoaches = 0,
}) {
  final int from = route.indexOf(fromCode);
  final int to = route.indexOf(toCode);
  if (from < 0 || to < 0 || to <= from) {
    return '';
  }

  final StringBuffer buffer = StringBuffer();
  if (missingCoaches > 0) {
    buffer.writeln(
      'Kuch dabbe padhe nahi gaye ($missingCoaches), plan adhura ho sakta hai.',
    );
  }

  /// True when some read berth is free on this leg. Matched by route position,
  /// so a berth that started earlier still counts.
  bool freeOnLeg(int leg) {
    for (final CoachVacancies coach in vacancies) {
      for (final BerthRow row in coach.rows) {
        for (final VacantSegment segment in row.segments) {
          final int sFrom = route.indexOf(segment.from);
          final int sTo = route.indexOf(segment.to);
          if (sFrom >= 0 && sTo > sFrom && sFrom <= leg && leg < sTo) {
            return true;
          }
        }
      }
    }
    return false;
  }

  int step = 1;
  int i = from;
  BerthRow? previous;
  while (i < to) {
    BerthRow? best;
    int bestEnd = i;
    for (final CoachVacancies coach in vacancies) {
      for (final BerthRow row in coach.rows) {
        for (final VacantSegment segment in row.segments) {
          final int sFrom = route.indexOf(segment.from);
          final int sTo = route.indexOf(segment.to);
          if (sFrom < 0 || sTo < 0 || sTo <= sFrom) {
            continue;
          }
          // Covers this leg, even if it began before it.
          if (sFrom <= i && i < sTo) {
            if (sTo > bestEnd) {
              bestEnd = sTo;
              best = row;
            } else if (sTo == bestEnd &&
                previous != null &&
                row == previous &&
                best != previous) {
              // Same length: stay in the berth we are already in.
              best = row;
            }
          }
        }
      }
    }

    final String fromLabel = label(route[i]);
    if (best == null) {
      // Stand until a berth is free again, and say it in one line.
      int j = i + 1;
      while (j < to && !freeOnLeg(j)) {
        j++;
      }
      buffer.writeln('$step. $fromLabel se ${label(route[j])}: khade raho.');
      i = j;
    } else {
      buffer.writeln(
        '$step. $fromLabel se ${label(route[bestEnd])}: dabba ${best.coachName}, '
        'berth ${best.berth.berthNo} (${best.berth.typeName}).',
      );
      previous = best;
      i = bestEnd;
    }
    step++;
  }

  buffer
    ..writeln()
    ..writeln(kPlanDisclaimer);
  return buffer.toString();
}

/// "Chart padha gaya: 20-12-2026 07:54" in the device's local time.
String readTimeLine(DateTime at) {
  String two(int v) => v.toString().padLeft(2, '0');
  final DateTime local = at.toLocal();
  return 'Chart padha gaya: ${two(local.day)}-${two(local.month)}-${local.year} '
      '${two(local.hour)}:${two(local.minute)}';
}

/// "4 ghante 5 min", "45 min", "2 ghante". Never a guess: minutes are given.
String durationText(int minutes) {
  if (minutes <= 0) {
    return '';
  }
  final int hours = minutes ~/ 60;
  final int mins = minutes % 60;
  if (hours == 0) {
    return '$mins min';
  }
  if (mins == 0) {
    return '$hours ghante';
  }
  return '$hours ghante $mins min';
}

/// Minutes from one stop's departure to another's arrival, honouring day
/// offsets so an overnight leg is not negative.
int? legMinutes(StopTime from, StopTime to) {
  final String? dep = from.departure ?? from.arrival;
  final String? arr = to.arrival ?? to.departure;
  if (dep == null || arr == null) {
    return null;
  }
  final int? depMin = _hhmm(dep);
  final int? arrMin = _hhmm(arr);
  if (depMin == null || arrMin == null) {
    return null;
  }
  final int startDay = from.day;
  final int endDay = to.day;
  final int minutes = (endDay - startDay) * 24 * 60 + (arrMin - depMin);
  return minutes < 0 ? null : minutes;
}

int? _hhmm(String value) {
  final List<String> parts = value.split(':');
  if (parts.length != 2) {
    return null;
  }
  final int? h = int.tryParse(parts[0]);
  final int? m = int.tryParse(parts[1]);
  if (h == null || m == null) {
    return null;
  }
  return h * 60 + m;
}

/// The bracket that follows a vacant stretch: time, distance and quota, with
/// only what is actually known.
String stretchDetail({
  required int? minutes,
  required int? km,
  required String quota,
}) {
  final List<String> parts = <String>[];
  final String time = minutes == null ? '' : durationText(minutes);
  if (time.isNotEmpty) {
    parts.add(time);
  }
  if (km != null && km > 0) {
    parts.add('$km km');
  }
  final String q = quota.trim().toUpperCase();
  if (q.isNotEmpty) {
    if (q == 'GN' || q == 'TQ' || q == 'PT') {
      parts.add('quota $q');
    } else {
      parts.add('quota $q, TTE hi allot karta hai');
    }
  }
  return parts.isEmpty ? '' : ' (${parts.join(', ')})';
}

/// The line every plan must start with.
const String kPlanHeader =
    'Ye plan tab kaam aata hai jab aapke paas valid ticket ho (jaise Current '
    'ticket) ya TTE ne berth allot ki ho. Bina valid ticket ke reserved dabbe '
    'me baithna jurm hai.';

/// One step of the whole-journey plan.
class PlanStep {
  const PlanStep({
    required this.from,
    required this.to,
    required this.minutes,
    required this.km,
    this.coachName,
    this.berthNo,
    this.typeName,
    this.quota,
  });

  final String from;
  final String to;
  final int? minutes;
  final int? km;
  final String? coachName;
  final int? berthNo;
  final String? typeName;
  final String? quota;

  bool get isSitting => coachName != null && berthNo != null;
}

/// The whole journey: header, totals, steps, and the list to show a TTE.
String fullPlanText({
  required List<StopTime> stops,
  required String fromCode,
  required String toCode,
  required List<CoachVacancies> vacancies,
  required String Function(String code) label,
}) {
  final int from = stops.indexWhere((StopTime s) => s.code == fromCode);
  final int to = stops.indexWhere((StopTime s) => s.code == toCode);
  if (from < 0 || to < 0 || to <= from) {
    return '';
  }

  final List<PlanStep> steps = <PlanStep>[];
  int i = from;
  BerthRow? previous;
  while (i < to) {
    BerthRow? best;
    int bestEnd = i;
    for (final CoachVacancies coach in vacancies) {
      for (final BerthRow row in coach.rows) {
        for (final VacantSegment segment in row.segments) {
          final int sFrom =
              stops.indexWhere((StopTime s) => s.code == segment.from);
          final int sTo =
              stops.indexWhere((StopTime s) => s.code == segment.to);
          if (sFrom < 0 || sTo < 0 || sTo <= sFrom) {
            continue;
          }
          if (sFrom <= i && i < sTo) {
            if (sTo > bestEnd) {
              bestEnd = sTo;
              best = row;
            } else if (sTo == bestEnd &&
                previous != null &&
                row == previous &&
                best != previous) {
              best = row;
            }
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
          km: _kmBetween(stops[i], stops[j]),
        ),
      );
      i = j;
      continue;
    }
    final VacantSegment segment = best.segments.firstWhere(
      (VacantSegment s) =>
          s.from == stops[i].code ||
          stops.indexWhere((StopTime x) => x.code == s.from) <= i,
      orElse: () => best!.segments.first,
    );
    steps.add(
      PlanStep(
        from: stops[i].code,
        to: stops[bestEnd].code,
        minutes: legMinutes(stops[i], stops[bestEnd]),
        km: _kmBetween(stops[i], stops[bestEnd]),
        coachName: best.coachName,
        berthNo: best.berth.berthNo,
        typeName: best.berth.typeName,
        quota: segment.quota,
      ),
    );
    previous = best;
    i = bestEnd;
  }

  final StringBuffer buffer = StringBuffer()
    ..writeln(kPlanHeader)
    ..writeln();

  int sitting = 0;
  int standing = 0;
  int changes = 0;
  String? lastCoach;
  for (final PlanStep step in steps) {
    if (step.isSitting) {
      sitting += step.minutes ?? 0;
      if (lastCoach != null && lastCoach != step.coachName) {
        changes++;
      }
      lastCoach = step.coachName;
    } else {
      standing += step.minutes ?? 0;
    }
  }
  final int? totalMinutes = legMinutes(stops[from], stops[to]);

  buffer.writeln(
    'Kul safar: ${totalMinutes == null ? 'samay pata nahi' : durationText(totalMinutes)}'
    ' · baithne ka samay: ${durationText(sitting).isEmpty ? 'koi nahi' : durationText(sitting)}'
    ' · khade rehne ka samay: ${durationText(standing).isEmpty ? 'koi nahi' : durationText(standing)}'
    ' · dabba badalna: $changes baar',
  );
  buffer.writeln();

  int n = 1;
  for (final PlanStep step in steps) {
    final String detail = stretchDetail(
      minutes: step.minutes,
      km: step.km,
      quota: '',
    );
    final String where = '${label(step.from)} se ${label(step.to)}$detail';
    if (step.isSitting) {
      buffer.writeln(
        '$n. $where: dabba ${step.coachName}, berth ${step.berthNo} '
        '(${step.typeName}) — ye berth khali dikh rahi hai'
        '${step.quota == null ? '' : ', TTE se ye berth maango'}',
      );
      // If the next step is somewhere else, say the berth has to be left.
      if (n < steps.length) {
        buffer.writeln('   ${label(step.to)} par ye berth chhodni hogi.');
      }
    } else {
      buffer.writeln('$n. $where: koi berth khali nahi, khade raho.');
    }
    n++;
  }

  final List<PlanStep> sittingSteps =
      steps.where((PlanStep s) => s.isSitting).toList(growable: false);
  if (sittingSteps.isNotEmpty) {
    buffer
      ..writeln()
      ..writeln('TTE ko dikhane ke liye:');
    for (final PlanStep step in sittingSteps) {
      buffer.writeln(
        '  dabba ${step.coachName}, berth ${step.berthNo}: '
        '${label(step.from)} se ${label(step.to)} tak khali',
      );
    }
  }

  buffer
    ..writeln()
    ..writeln(kPlanDisclaimer);
  return buffer.toString();
}

int? _kmBetween(StopTime from, StopTime to) {
  final int? a = from.km;
  final int? b = to.km;
  if (a == null || b == null) {
    return null;
  }
  final int diff = b - a;
  return diff > 0 ? diff : null;
}

/// Distance between two stops in km, when the schedule gives it.
int? kmBetween(StopTime from, StopTime to) => _kmBetween(from, to);

/// One line of the berth list, with time, distance and quota when known.
String berthListLine(
  BerthRow row,
  List<StopTime> stops,
  String Function(String code) label,
) {
  final List<String> parts = <String>[];
  for (final VacantSegment segment in row.segments) {
    final int i = stops.indexWhere((StopTime s) => s.code == segment.from);
    final int j = stops.indexWhere((StopTime s) => s.code == segment.to);
    final int? minutes =
        (i >= 0 && j >= 0 && j > i) ? legMinutes(stops[i], stops[j]) : null;
    final int? km =
        (i >= 0 && j >= 0 && j > i) ? _kmBetween(stops[i], stops[j]) : null;
    parts.add(
      '${label(segment.from)} se ${label(segment.to)} tak khali'
      '${stretchDetail(minutes: minutes, km: km, quota: segment.quota)}',
    );
  }
  return 'Berth ${row.berth.berthNo} - ${row.berth.typeLabel}: ${parts.join('; ')}';
}
