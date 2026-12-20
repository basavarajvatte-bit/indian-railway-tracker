import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/features/vacant_berths/berth_parser.dart';
import 'package:railpath/features/vacant_berths/seat_plan_text.dart';

const List<String> route = <String>['LTT', 'TNA', 'CAN', 'KYJ', 'TVC'];

String label(String code) => code;

CoachVacancies coach(String name, List<BerthRow> rows) =>
    CoachVacancies(coachName: name, rows: rows);

Berth berthOf(int no, String code, List<BerthSplit> splits) => Berth(
      berthNo: no,
      berthCode: code,
      from: 'LTT',
      to: 'TVC',
      enabled: true,
      cabin: null,
      splits: splits,
    );

BerthSplit split(int no, String from, String to, bool? occupancy,
        {String quota = 'GN'}) =>
    BerthSplit(
      splitNo: no,
      from: from,
      to: to,
      quota: quota,
      occupancy: occupancy,
    );

void main() {
  test('a free berth the whole way is a single sit step', () {
    final CoachVacancies c = coach('S4', <BerthRow>[
      BerthRow(
        coachName: 'S4',
        berth: berthOf(23, 'L', <BerthSplit>[split(1, 'LTT', 'TVC', false)]),
        segments: const <VacantSegment>[
          VacantSegment(from: 'LTT', to: 'TVC', quota: 'GN'),
        ],
      ),
    ]);

    final String plan = seatPlanText(
      route: route,
      fromCode: 'LTT',
      toCode: 'TVC',
      vacancies: <CoachVacancies>[c],
      label: label,
    );

    expect(plan, contains('1. LTT se TVC: dabba S4, berth 23 (Lower (L)).'));
    expect(plan, contains(kPlanDisclaimer));
  });

  test('a stretch with no free berth anywhere says to stand', () {
    final CoachVacancies c = coach('S4', <BerthRow>[
      BerthRow(
        coachName: 'S4',
        berth: berthOf(23, 'L', <BerthSplit>[split(1, 'LTT', 'TNA', false)]),
        segments: const <VacantSegment>[
          VacantSegment(from: 'LTT', to: 'TNA', quota: 'GN'),
        ],
      ),
    ]);

    final String plan = seatPlanText(
      route: route,
      fromCode: 'LTT',
      toCode: 'TVC',
      vacancies: <CoachVacancies>[c],
      label: label,
    );

    expect(plan, contains('1. LTT se TNA: dabba S4, berth 23'));
    expect(plan, contains('2. TNA se CAN: koi berth khali nahi, khade raho.'));
  });

  test('a missing coach is named as a gap, not as free', () {
    final String plan = seatPlanText(
      route: route,
      fromCode: 'LTT',
      toCode: 'TVC',
      vacancies: const <CoachVacancies>[],
      label: label,
      missingCoaches: 2,
    );

    expect(plan, contains('Kuch dabbe padhe nahi gaye (2)'));
    expect(plan, contains('khade raho'));
    expect(plan, isNot(contains('dabba ')));
  });

  test('the read time is shown in local time', () {
    expect(
      readTimeLine(DateTime(2026, 12, 20, 7, 54)),
      'Chart padha gaya: 20-12-2026 07:54',
    );
  });
}
