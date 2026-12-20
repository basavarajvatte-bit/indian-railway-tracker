import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/features/vacant_berths/berth_parser.dart';
import 'package:railpath/features/vacant_berths/journey_planner.dart';
import 'package:railpath/features/vacant_berths/seat_plan_text.dart';

const List<StopTime> stops = <StopTime>[
  StopTime(code: 'BCT', day: 1, departure: '17:00', km: 0),
  StopTime(code: 'DD', day: 1, arrival: '21:05', departure: '21:10', km: 190),
  StopTime(code: 'BPL', day: 2, arrival: '06:10', departure: '06:20', km: 840),
  StopTime(code: 'NDLS', day: 2, arrival: '08:20', km: 1030),
];

String label(String code) => code;

List<CoachVacancies> oneBerth(String quota) => <CoachVacancies>[
      CoachVacancies(
        coachName: 'B1',
        rows: <BerthRow>[
          BerthRow(
            coachName: 'B1',
            berth: const Berth(
              berthNo: 1,
              berthCode: 'L',
              from: 'BCT',
              to: 'DD',
              enabled: true,
              cabin: null,
              splits: <BerthSplit>[],
            ),
            segments: <VacantSegment>[
              VacantSegment(from: 'BCT', to: 'DD', quota: quota),
            ],
          ),
        ],
      ),
    ];

void main() {
  test('the totals line carries the total, sitting and standing time', () {
    final String plan = fullPlanText(
      stops: stops,
      fromCode: 'BCT',
      toCode: 'NDLS',
      vacancies: oneBerth('GN'),
      label: label,
    );
    // BCT 17:00 to NDLS 08:20 the next day is 15 ghante 20 min.
    expect(plan, contains('Kul safar: 15 ghante 20 min'));
    expect(plan, contains('baithne ka samay: 4 ghante 5 min'));
    expect(plan, contains('khade rehne ka samay:'));
    expect(plan, contains('dabba badalna:'));
  });

  test('a missing distance shows the time only, never a guess', () {
    const List<StopTime> noKm = <StopTime>[
      StopTime(code: 'BCT', day: 1, departure: '17:00'),
      StopTime(code: 'DD', day: 1, arrival: '21:05'),
    ];
    final String line = berthListLine(
      oneBerth('GN').first.rows.first,
      noKm,
      label,
    );
    expect(line, contains('4 ghante 5 min'));
    expect(line, isNot(contains('km')));
  });

  test('a TTE quota says who allots it, in the berth list too', () {
    final String line = berthListLine(
      oneBerth('HO').first.rows.first,
      stops,
      label,
    );
    expect(line, contains('quota HO, TTE hi allot karta hai'));
  });

  test('an overnight leg is not negative', () {
    const StopTime a = StopTime(code: 'BPL', day: 1, departure: '23:50');
    const StopTime b = StopTime(code: 'NDLS', day: 2, arrival: '03:40');
    expect(legMinutes(a, b), 230);
    expect(durationText(230), '3 ghante 50 min');
  });

  test('the plan carries the header, the totals and the steps', () {
    const CoachVacancies coach = CoachVacancies(
      coachName: 'B1',
      rows: <BerthRow>[
        BerthRow(
          coachName: 'B1',
          berth: Berth(
            berthNo: 1,
            berthCode: 'L',
            from: 'BCT',
            to: 'DD',
            enabled: true,
            cabin: null,
            splits: <BerthSplit>[],
          ),
          segments: <VacantSegment>[
            VacantSegment(from: 'BCT', to: 'DD', quota: 'GN'),
          ],
        ),
      ],
    );

    final String plan = fullPlanText(
      stops: stops,
      fromCode: 'BCT',
      toCode: 'NDLS',
      vacancies: <CoachVacancies>[coach],
      label: label,
    );

    expect(plan, contains(kPlanHeader));
    expect(plan, contains('Kul safar:'));
    expect(plan, contains('dabba B1, berth 1'));
    expect(plan, contains('ye berth khali dikh rahi hai'));
    expect(plan, contains('par ye berth chhodni hogi'));
    expect(plan, contains('khade raho'));
    expect(plan, contains('TTE ko dikhane ke liye:'));
    expect(plan, contains(kPlanDisclaimer));
    expect(plan, isNot(contains('chhup')));
  });
}
