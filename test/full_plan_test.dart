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

void main() {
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
