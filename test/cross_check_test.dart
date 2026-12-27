import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/features/vacant_berths/berth_parser.dart';
import 'package:railpath/features/vacant_berths/chart_coaches.dart';
import 'package:railpath/features/vacant_berths/chart_runner.dart';
import 'package:railpath/features/vacant_berths/cross_check.dart';

const List<String> route = <String>['LTT', 'TNA', 'TVC'];

final ChartAnswer answer = ChartAnswer(
  path: '/online-charts/api/coachComposition',
  status: 200,
  body: jsonEncode(<String, Object?>{
    'coachName': 'B1',
    'bdd': <Object?>[
      <String, Object?>{
        'berthNo': 1,
        'berthCode': 'L',
        'enable': true,
        'bsd': <Object?>[
          <String, Object?>{'from': 'LTT', 'to': 'TVC', 'occupancy': false},
        ],
      },
    ],
  }),
);

BerthRow row(int number) => BerthRow(
      coachName: 'B1',
      berth: Berth(
        berthNo: number,
        berthCode: 'L',
        from: 'LTT',
        to: 'TVC',
        enabled: true,
        cabin: null,
        splits: const <BerthSplit>[],
      ),
      segments: const <VacantSegment>[
        VacantSegment(from: 'LTT', to: 'TVC', quota: 'GN'),
      ],
    );

CrossCheckResult run(List<BerthRow> rows) => crossCheck(
      answers: <ChartAnswer>[answer],
      route: route,
      fromCode: 'LTT',
      toCode: 'TVC',
      coaches: const <ChartCoach>[ChartCoach(name: 'B1')],
      shown: <CoachVacancies>[CoachVacancies(coachName: 'B1', rows: rows)],
      missingCoaches: const <String>[],
      plan: null,
    );

void main() {
  test('matching data passes', () {
    final CrossCheckResult result = run(<BerthRow>[row(1)]);
    expect(result.errors, isEmpty);
    expect(result.warnings, isEmpty);
    expect(result.berthsChecked, 1);
  });

  test('a berth the chart does not have free is reported', () {
    expect(run(<BerthRow>[row(1), row(2)]).isWrong, isTrue);
  });

  test('a free berth missing from the screen is reported', () {
    expect(run(const <BerthRow>[]).isWrong, isTrue);
  });
}
