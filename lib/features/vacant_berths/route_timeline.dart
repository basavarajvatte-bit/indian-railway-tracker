import 'package:flutter/material.dart';

import '../../core/time_format.dart';
import 'berth_parser.dart';
import 'station_vacancies.dart';
import 'timeline_theme.dart';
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
    this.vacantHere = const <StationBerth>[],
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

  /// Berths free from this station onwards, cut at the destination.
  final List<StationBerth> vacantHere;
  final bool isLive;
  final bool passed;

  bool get canSit => coachName != null && berthNo != null;
}

/// The small line under a station name: the distance when it is known, and a
/// note for a station already passed. A missing distance is left out entirely.
String stationSubtitle({int? km, bool passed = false}) {
  final List<String> parts = <String>[
    if (km != null) '$km km',
    if (passed) 'nikal gayi',
  ];
  return parts.join('  ·  ');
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
  Map<String, List<StationBerth>> vacanciesByStation =
      const <String, List<StationBerth>>{},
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
        vacantHere: vacanciesByStation[stop.code] ?? const <StationBerth>[],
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
    return Column(
      children: <Widget>[
        for (final TimelineStop row in rows)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SizedBox(
                width: 60,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    Text(
                      formatClock(row.stop.arrival),
                      style: const TextStyle(fontSize: 11),
                    ),
                    Text(
                      formatClock(row.stop.departure),
                      style: const TextStyle(fontSize: 11),
                    ),
                  ],
                ),
              ),
              Column(
                children: <Widget>[
                  const SizedBox(height: 6),
                  Icon(
                    row.isLive ? Icons.train : Icons.circle,
                    size: row.isLive ? 14 : 8,
                    color: row.vacantHere.isEmpty
                        ? TimelineTheme.grey
                        : TimelineTheme.green,
                  ),
                  Container(width: 2, height: 56, color: TimelineTheme.line),
                ],
              ),
              const SizedBox(width: 8),
              Expanded(
                child: StationCard(row: row, label: label, onTap: onTap),
              ),
            ],
          ),
      ],
    );
  }
}

/// One station card: the pill, the three longest berths, and the full list.
class StationCard extends StatefulWidget {
  const StationCard({
    required this.row,
    required this.label,
    this.onTap,
    super.key,
  });

  final TimelineStop row;
  final String Function(String code) label;
  final void Function(String code)? onTap;

  @override
  State<StationCard> createState() => _StationCardState();
}

class _StationCardState extends State<StationCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final List<StationBerth> berths = widget.row.vacantHere;
    return Card(
      color: TimelineTheme.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TimelineTheme.cardRadius),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  // Tapping the station picks it as Kahan se / Kahan tak, as
                  // the old row did. The chips and the buttons keep their own
                  // taps.
                  child: InkWell(
                    onTap: widget.onTap == null
                        ? null
                        : () => widget.onTap!(widget.row.stop.code),
                    child: Text(
                      widget.label(widget.row.stop.code),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                if (berths.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: TimelineTheme.deepGreen,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${berths.length} berth khali',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: TimelineTheme.green,
                      ),
                    ),
                  ),
              ],
            ),
            if (stationSubtitle(
              km: widget.row.stop.km,
              passed: widget.row.passed,
            ).isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  stationSubtitle(
                    km: widget.row.stop.km,
                    passed: widget.row.passed,
                  ),
                  style: theme.textTheme.bodySmall,
                ),
              ),
            for (final StationBerth berth in berths.take(3))
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: TimelineTheme.deepGreen,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${berth.coachName} · berth ${berth.berthNo} '
                        '(${berth.typeName})',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: TimelineTheme.green,
                        ),
                      ),
                    ),
                    Text(
                      <String>[
                        '${widget.label(berth.fromCode)} se '
                            '${widget.label(berth.toCode)} tak',
                        if (berth.minutes != null) durationText(berth.minutes!),
                        if (berth.km != null) '${berth.km} km',
                      ].join(' · '),
                      style: theme.textTheme.bodySmall,
                    ),
                    if (TimelineTheme.needsTte(berth.quota))
                      Text(
                        'quota ${berth.quota}, TTE hi allot karta hai',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: TimelineTheme.amber,
                        ),
                      ),
                  ],
                ),
              ),
            if (berths.length > 3)
              TextButton(
                onPressed: () => setState(() => _open = !_open),
                child: Text(
                  _open ? 'Kam dikhao' : 'Pura dekho (${berths.length} berth)',
                ),
              ),
            if (_open)
              SizedBox(
                height: 240,
                child: ListView.builder(
                  itemCount: berths.length,
                  itemBuilder: (BuildContext context, int i) {
                    final StationBerth berth = berths[i];
                    return ListTile(
                      dense: true,
                      title: Text(
                        'Dabba ${berth.coachName} · Berth ${berth.berthNo} · '
                        '${berth.typeName}',
                        style: theme.textTheme.bodySmall,
                      ),
                      subtitle: Text(
                        '${widget.label(berth.fromCode)} se '
                        '${widget.label(berth.toCode)} tak khali',
                        style: theme.textTheme.labelSmall,
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
