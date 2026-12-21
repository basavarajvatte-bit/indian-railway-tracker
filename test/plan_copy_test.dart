import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/features/vacant_berths/group_planner.dart';
import 'package:railpath/features/vacant_berths/journey_planner.dart';
import 'package:railpath/features/vacant_berths/seat_plan_screen.dart';
import 'package:railpath/features/vacant_berths/seat_plan_text.dart';

const List<StopTime> stops = <StopTime>[
  StopTime(code: 'TNA', day: 1, departure: '11:57', km: 16),
  StopTime(code: 'PNVL', day: 1, arrival: '12:37', km: 49),
];

GroupPlan group() => const GroupPlan(
      passengers: <PassengerPlan>[
        PassengerPlan(
          label: 'P1',
          steps: <PlanStep>[
            PlanStep(
              from: 'TNA',
              to: 'PNVL',
              minutes: 40,
              km: 33,
              coachName: 'B2',
              berthNo: 14,
              typeName: 'Lower',
              quota: 'GN',
            ),
          ],
          standingMinutes: 0,
          sittingMinutes: 40,
        ),
        PassengerPlan(
          label: 'P2',
          steps: <PlanStep>[
            PlanStep(from: 'TNA', to: 'PNVL', minutes: 40, km: 33),
          ],
          standingMinutes: 40,
          sittingMinutes: 0,
        ),
      ],
      totalStandingMinutes: 40,
      note: '',
    );

void main() {
  test('two passengers get one labelled line each', () {
    final String text = planCopyText(
      group: group(),
      stops: stops,
      fromCode: 'TNA',
      toCode: 'PNVL',
      label: (String code) => code,
      singlePassengerText: false,
    );
    expect(text, contains('P1  TNA se PNVL  Dabba B2 berth 14 (Lower)'));
    expect(text, contains('P2 ko TNA se PNVL tak seat nahi mili'));
  });

  test('one passenger keeps the old text', () {
    final String text = planCopyText(
      group: group(),
      stops: stops,
      fromCode: 'TNA',
      toCode: 'PNVL',
      label: (String code) => code,
      singlePassengerText: true,
    );
    expect(text, contains(kPlanHeader));
    expect(text, isNot(contains('P1')));
  });
}
