import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/features/vacant_berths/berth_parser.dart';
import 'package:railpath/features/vacant_berths/group_planner.dart';
import 'package:railpath/features/vacant_berths/journey_planner.dart';
import 'package:railpath/features/vacant_berths/seat_plan_text.dart';

const List<StopTime> stops = <StopTime>[
  StopTime(code: 'ST', day: 1, departure: '17:00', km: 0),
  StopTime(code: 'BRC', day: 1, arrival: '19:10', departure: '19:15', km: 145),
  StopTime(code: 'RTM', day: 1, arrival: '23:00', departure: '23:05', km: 350),
  StopTime(code: 'BCT', day: 2, arrival: '08:35', km: 700),
];

BerthRow row(String coach, int no, String from, String to) => BerthRow(
  coachName: coach,
  berth: Berth(
    berthNo: no,
    berthCode: 'L',
    from: from,
    to: to,
    enabled: true,
    cabin: null,
    splits: const <BerthSplit>[],
  ),
  segments: <VacantSegment>[VacantSegment(from: from, to: to, quota: 'GN')],
);

void main() {
  test('one passenger behaves exactly like before', () {
    final GroupPlan plan = planForPassengers(
      stops: stops,
      fromCode: 'ST',
      toCode: 'BCT',
      vacancies: <CoachVacancies>[
        CoachVacancies(
          coachName: 'B2',
          rows: <BerthRow>[row('B2', 14, 'ST', 'BCT')],
        ),
      ],
      count: 1,
    );
    expect(plan.passengers, hasLength(1));
    expect(plan.passengers.first.label, 'P1');
    expect(plan.passengers.first.steps.first.coachName, 'B2');
    expect(plan.passengers.first.steps.first.berthNo, 14);
    expect(plan.totalStandingMinutes, 0);
  });

  test('two passengers and one berth: one sits, the other stands', () {
    final GroupPlan plan = planForPassengers(
      stops: stops,
      fromCode: 'ST',
      toCode: 'BCT',
      vacancies: <CoachVacancies>[
        CoachVacancies(
          coachName: 'B2',
          rows: <BerthRow>[row('B2', 14, 'ST', 'BCT')],
        ),
      ],
      count: 2,
    );
    expect(plan.seatedCount, 1);
    expect(
      plan.passengers.where((PassengerPlan p) => p.standingMinutes > 0),
      hasLength(1),
    );
    expect(plan.note, contains('1 of 2'));
  });

  test('three passengers never share a berth on an overlapping stretch', () {
    final GroupPlan plan = planForPassengers(
      stops: stops,
      fromCode: 'ST',
      toCode: 'BCT',
      vacancies: <CoachVacancies>[
        CoachVacancies(
          coachName: 'B2',
          rows: <BerthRow>[
            row('B2', 14, 'ST', 'BCT'),
            row('B2', 15, 'ST', 'RTM'),
            row('B2', 16, 'BRC', 'BCT'),
          ],
        ),
      ],
      count: 3,
    );

    final Map<String, int> taken = <String, int>{};
    for (final PassengerPlan p in plan.passengers) {
      for (final PlanStep step in p.steps) {
        if (!step.isSitting) {
          continue;
        }
        final String key = '${step.coachName}-${step.berthNo}-${step.from}';
        expect(
          taken.containsKey(key),
          isFalse,
          reason: 'berth given twice: $key',
        );
        taken[key] = 1;
      }
    }
    expect(plan.passengers, hasLength(3));
  });

  test(
    'a berth free from before the boarding point is still given only once',
    () {
      // The berth is free CSMT..TVC; the journey is Thane..Roha.
      const List<StopTime> longStops = <StopTime>[
        StopTime(code: 'CSMT', day: 1, departure: '16:00', km: 0),
        StopTime(
          code: 'TNA',
          day: 1,
          arrival: '16:30',
          departure: '16:32',
          km: 20,
        ),
        StopTime(
          code: 'PNVL',
          day: 1,
          arrival: '17:05',
          departure: '17:07',
          km: 55,
        ),
        StopTime(
          code: 'ROHA',
          day: 1,
          arrival: '18:20',
          departure: '18:22',
          km: 130,
        ),
        StopTime(code: 'TVC', day: 2, arrival: '18:40', km: 900),
      ];
      final GroupPlan plan = planForPassengers(
        stops: longStops,
        fromCode: 'TNA',
        toCode: 'ROHA',
        vacancies: <CoachVacancies>[
          CoachVacancies(
            coachName: 'B2',
            rows: <BerthRow>[row('B2', 14, 'CSMT', 'TVC')],
          ),
        ],
        count: 2,
      );
      expect(plan.seatedCount, 1, reason: 'the same berth must not go to both');
    },
  );

  test('a reservation covers only the part that was taken', () {
    const Reserved taken = Reserved('B2', 14, 1, 2);
    expect(taken.covers(1), isTrue);
    expect(taken.covers(2), isFalse, reason: 'from Panvel onwards it is free');
  });

  test('the invariant holds even when a segment starts before boarding', () {
    const List<StopTime> longStops = <StopTime>[
      StopTime(code: 'CSMT', day: 1, departure: '16:00', km: 0),
      StopTime(
        code: 'TNA',
        day: 1,
        arrival: '16:30',
        departure: '16:32',
        km: 20,
      ),
      StopTime(
        code: 'PNVL',
        day: 1,
        arrival: '17:05',
        departure: '17:07',
        km: 55,
      ),
      StopTime(
        code: 'ROHA',
        day: 1,
        arrival: '18:20',
        departure: '18:22',
        km: 130,
      ),
    ];
    final GroupPlan plan = planForPassengers(
      stops: longStops,
      fromCode: 'TNA',
      toCode: 'ROHA',
      vacancies: <CoachVacancies>[
        CoachVacancies(
          coachName: 'B2',
          rows: <BerthRow>[
            row('B2', 14, 'CSMT', 'ROHA'),
            row('B2', 15, 'CSMT', 'PNVL'),
          ],
        ),
      ],
      count: 6,
    );

    for (int i = 0; i < longStops.length; i++) {
      final Map<String, int> here = <String, int>{};
      for (final PassengerPlan p in plan.passengers) {
        for (final PlanStep step in p.steps) {
          if (!step.isSitting) {
            continue;
          }
          final int a = longStops.indexWhere(
            (StopTime s) => s.code == step.from,
          );
          final int b = longStops.indexWhere((StopTime s) => s.code == step.to);
          if (a <= i && i < b) {
            final String key = '${step.coachName}-${step.berthNo}';
            here[key] = (here[key] ?? 0) + 1;
            expect(here[key], 1, reason: 'berth $key used twice at index $i');
          }
        }
      }
    }
  });

  test('six passengers still return without overlapping berths', () {
    final List<BerthRow> rows = <BerthRow>[
      for (int i = 1; i <= 4; i++) row('B2', 10 + i, 'ST', 'BCT'),
    ];
    final GroupPlan plan = planForPassengers(
      stops: stops,
      fromCode: 'ST',
      toCode: 'BCT',
      vacancies: <CoachVacancies>[CoachVacancies(coachName: 'B2', rows: rows)],
      count: 6,
    );
    expect(plan.passengers, hasLength(6));
    expect(plan.seatedCount, lessThanOrEqualTo(4));
  });
}
