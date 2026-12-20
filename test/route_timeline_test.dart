import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/features/vacant_berths/berth_parser.dart';
import 'package:railpath/features/vacant_berths/journey_planner.dart';
import 'package:railpath/features/vacant_berths/route_timeline.dart';

const List<StopTime> stops = <StopTime>[
  StopTime(code: 'TNA', day: 1, arrival: '11:57', departure: '12:10', km: 16),
  StopTime(code: 'PNVL', day: 1, arrival: '12:37', departure: '12:59', km: 49),
  StopTime(code: 'ROHA', day: 1, arrival: '14:42', departure: '14:45', km: 124),
];

void main() {
  test('a berth free from a station shows coach and number on that row', () {
    const CoachVacancies coach = CoachVacancies(
      coachName: 'B4',
      rows: <BerthRow>[
        BerthRow(
          coachName: 'B4',
          berth: Berth(
            berthNo: 23,
            berthCode: 'L',
            from: 'TNA',
            to: 'PNVL',
            enabled: true,
            cabin: null,
            splits: <BerthSplit>[],
          ),
          segments: <VacantSegment>[
            VacantSegment(from: 'TNA', to: 'PNVL', quota: 'GN'),
          ],
        ),
      ],
    );

    final List<TimelineStop> rows = buildTimeline(
      stops: stops,
      vacancies: <CoachVacancies>[coach],
      passedCodes: const <String>{},
      liveCode: 'PNVL',
    );

    expect(rows, hasLength(3));
    expect(rows[0].canSit, isTrue);
    expect(rows[0].coachName, 'B4');
    expect(rows[0].berthNo, 23);
    // The badge must say where the free stretch ends.
    expect(rows[0].toCode, 'PNVL');
    expect(rows[0].quota, 'GN');
    expect(rows[1].canSit, isFalse);
    expect(rows[1].isLive, isTrue);
    expect(rows[2].canSit, isFalse);
  });

  test('a passed station is marked, not removed', () {
    final List<TimelineStop> rows = buildTimeline(
      stops: stops,
      vacancies: const <CoachVacancies>[],
      passedCodes: const <String>{'TNA'},
    );
    expect(rows, hasLength(3));
    expect(rows.first.passed, isTrue);
    expect(rows.last.passed, isFalse);
  });
}
