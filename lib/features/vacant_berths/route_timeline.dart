import 'package:flutter/material.dart';

import '../../core/time_format.dart';
import 'berth_parser.dart';
import 'group_planner.dart';
import 'seat_plan_text.dart';
import 'journey_planner.dart';

/// A station on the timeline, with what is free there.
class TimelineStop {
  const TimelineStop({
    required this.stop,
    this.coachName,
    this.berthNo,
    this.typeName,
    this.toCode,
    this.quota,
    this.seats = const <TimelineSeat>[],
    this.isLive = false,
    this.passed = false,
  });

  final StopTime stop;
  final String? coachName;
  final int? berthNo;
  final String? typeName;

  /// Where the free stretch ends, so the badge can say "TNA se PNVL tak".
  final String? toCode;
  final String? quota;

  /// One entry per passenger who is sitting from this station onwards.
  final List<TimelineSeat> seats;
  final bool isLive;
  final bool passed;

  bool get canSit => coachName != null && berthNo != null;
}

/// One passenger's seat on a timeline row.
class TimelineSeat {
  const TimelineSeat({
    required this.label,
    this.coachName,
    this.berthNo,
    this.standing = false,
  });

  final String label;
  final String? coachName;
  final int? berthNo;
  final bool standing;

  String get text =>
      standing ? '$label khada' : '$label ${coachName ?? ''}/${berthNo ?? ''}';
}

/// Builds the rows of the timeline: every stop, plus the best berth that is free
/// from that stop onwards, if any.
List<TimelineStop> buildTimeline({
  required List<StopTime> stops,
  required List<CoachVacancies> vacancies,
  required Set<String> passedCodes,
  String? liveCode,
  GroupPlan? group,
}) {
  final List<TimelineStop> out = <TimelineStop>[];
  for (final StopTime stop in stops) {
    BerthRow? best;
    VacantSegment? bestSegment;
    for (final CoachVacancies coach in vacancies) {
      for (final BerthRow row in coach.rows) {
        for (final VacantSegment segment in row.segments) {
          if (segment.from != stop.code) {
            continue;
          }
          if (best == null) {
            best = row;
            bestSegment = segment;
          }
        }
      }
    }
    final List<TimelineSeat> seats = <TimelineSeat>[];
    for (final PassengerPlan passenger
        in group?.passengers ?? const <PassengerPlan>[]) {
      for (final PlanStep step in passenger.steps) {
        if (step.from != stop.code) {
          continue;
        }
        seats.add(
          TimelineSeat(
            label: passenger.label,
            coachName: step.coachName,
            berthNo: step.berthNo,
            standing: !step.isSitting,
          ),
        );
        break;
      }
    }

    out.add(
      TimelineStop(
        seats: seats,
        stop: stop,
        coachName: best?.coachName,
        berthNo: best?.berth.berthNo,
        typeName: best?.berth.typeName,
        toCode: bestSegment?.to,
        quota: bestSegment?.quota,
        isLive: liveCode != null && liveCode == stop.code,
        passed: passedCodes.contains(stop.code),
      ),
    );
  }
  return out;
}

/// The vertical station timeline: a line with a dot per station, arrival times
/// on the left, departure times on the right, distance and platform in the
/// middle, and a seat badge where a berth is free.
class RouteTimeline extends StatelessWidget {
  const RouteTimeline({
    required this.rows,
    required this.label,
    this.onTap,
    super.key,
  });

  final List<TimelineStop> rows;
  final String Function(String code) label;
  final void Function(String code)? onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Column(
      children: <Widget>[
        for (int i = 0; i < rows.length; i++)
          InkWell(
            onTap: onTap == null ? null : () => onTap!(rows[i].stop.code),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  SizedBox(
                    width: 62,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: <Widget>[
                        Text(
                          formatClock(rows[i].stop.arrival),
                          style: theme.textTheme.bodySmall,
                        ),
                        Text(
                          formatClock(rows[i].stop.departure),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 24,
                    child: Column(
                      children: <Widget>[
                        Container(
                          width: 2,
                          height: 6,
                          color: i == 0
                              ? Colors.transparent
                              : theme.colorScheme.outlineVariant,
                        ),
                        Icon(
                          rows[i].isLive ? Icons.train : Icons.circle,
                          size: rows[i].isLive ? 16 : 10,
                          color: rows[i].passed
                              ? theme.colorScheme.outline
                              : theme.colorScheme.primary,
                        ),
                        Expanded(
                          child: Container(
                            width: 2,
                            color: i == rows.length - 1
                                ? Colors.transparent
                                : theme.colorScheme.outlineVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(left: 8, bottom: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            label(rows[i].stop.code),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: rows[i].passed
                                  ? theme.colorScheme.outline
                                  : null,
                            ),
                          ),
                          Text(
                            '${rows[i].stop.km ?? '--'} km'
                            '${rows[i].passed ? '  ·  nikal gayi' : ''}',
                            style: theme.textTheme.bodySmall,
                          ),
                          if (rows[i].seats.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: <Widget>[
                                  for (final TimelineSeat seat in rows[i].seats)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: seat.standing
                                            ? theme.colorScheme.errorContainer
                                            : theme
                                                .colorScheme.secondaryContainer,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        seat.text,
                                        style: theme.textTheme.labelSmall,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          if (rows[i].canSit && rows[i].seats.isEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.primaryContainer,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '🪑 ${rows[i].coachName} · berth ${rows[i].berthNo}'
                                  '${rows[i].typeName == null ? '' : ' (${rows[i].typeName})'}'
                                  '${rows[i].toCode == null ? '' : ' · ${label(rows[i].stop.code)} se ${label(rows[i].toCode!)} tak khali'}'
                                  '${rows[i].quota == null || rows[i].quota!.isEmpty ? '' : ' · quota ${rows[i].quota}'}',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
