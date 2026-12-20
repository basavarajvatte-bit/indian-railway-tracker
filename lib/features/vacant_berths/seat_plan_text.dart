import 'berth_parser.dart';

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
