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

    expect(plan, contains('1. LTT se TVC: dabba S4, berth 23 (Lower).'));
    expect(plan, contains(kPlanDisclaimer));
  });

  test('a stretch with no free berth leaves a gap, no stand line', () {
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
    // Standing is a gap between sitting steps, so no stand line appears.
    expect(plan, isNot(contains('khade raho')));
  });

  test('a berth that began earlier still counts on this leg', () {
    // A-F journey, five stops: A, B, C, E, F (E is a halt we skip sitting on).
    const List<String> route2 = <String>['A', 'B', 'C', 'E', 'F'];
    final CoachVacancies c = coach('S4', <BerthRow>[
      BerthRow(
        coachName: 'S4',
        berth: berthOf(10, 'L', <BerthSplit>[split(1, 'A', 'C', false)]),
        segments: const <VacantSegment>[
          VacantSegment(from: 'A', to: 'C', quota: 'GN'),
        ],
      ),
      BerthRow(
        coachName: 'S5',
        berth: berthOf(11, 'U', <BerthSplit>[split(1, 'B', 'F', false)]),
        segments: const <VacantSegment>[
          VacantSegment(from: 'B', to: 'F', quota: 'GN'),
        ],
      ),
    ]);

    final String plan = seatPlanText(
      route: route2,
      fromCode: 'A',
      toCode: 'F',
      vacancies: <CoachVacancies>[c],
      label: label,
    );

    expect(plan, contains('1. A se C: dabba S4, berth 10 (Lower).'));
    expect(plan, contains('2. C se F: dabba S5, berth 11 (Upper).'));
    expect(plan, isNot(contains('khade raho')));
  });

  test('the type is not doubled and standing is not printed', () {
    const List<String> route2 = <String>['A', 'B', 'C', 'E', 'F'];
    final CoachVacancies c = coach('S4', <BerthRow>[
      BerthRow(
        coachName: 'S4',
        berth: berthOf(10, 'R', <BerthSplit>[split(1, 'A', 'B', false)]),
        segments: const <VacantSegment>[
          VacantSegment(from: 'A', to: 'B', quota: 'GN'),
        ],
      ),
    ]);

    final String plan = seatPlanText(
      route: route2,
      fromCode: 'A',
      toCode: 'F',
      vacancies: <CoachVacancies>[c],
      label: label,
    );

    expect(plan, contains('1. A se B: dabba S4, berth 10 (Side Lower).'));
    // B to F is one stand line, not three.
    expect(plan, isNot(contains('khade raho')));
    expect(plan, isNot(contains('(Side Lower (R))')));
  });

  test('an equally long stretch keeps the berth from the previous step', () {
    const List<String> route2 = <String>['A', 'B', 'C', 'E', 'F'];
    // P is free A->C and C->E; R is free C->E only and is listed first.
    final CoachVacancies c = coach('S4', <BerthRow>[
      BerthRow(
        coachName: 'S6',
        berth: berthOf(12, 'U', <BerthSplit>[split(1, 'C', 'E', false)]),
        segments: const <VacantSegment>[
          VacantSegment(from: 'C', to: 'E', quota: 'GN'),
        ],
      ),
      BerthRow(
        coachName: 'S4',
        berth: berthOf(10, 'L', <BerthSplit>[
          split(1, 'A', 'C', false),
          split(2, 'C', 'E', false),
        ]),
        segments: const <VacantSegment>[
          VacantSegment(from: 'A', to: 'C', quota: 'GN'),
          VacantSegment(from: 'C', to: 'E', quota: 'GN'),
        ],
      ),
    ]);

    final String plan = seatPlanText(
      route: route2,
      fromCode: 'A',
      toCode: 'E',
      vacancies: <CoachVacancies>[c],
      label: label,
    );

    expect(plan, contains('1. A se C: dabba S4, berth 10 (Lower).'));
    // R is equally long, but the same berth as the previous step wins.
    expect(plan, contains('2. C se E: dabba S4, berth 10 (Lower).'));
    expect(plan, isNot(contains('berth 12')));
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
    expect(plan, isNot(contains('khade raho')));
    expect(plan, isNot(contains('dabba ')));
  });

  test('the read time is shown in local time', () {
    expect(
      readTimeLine(DateTime(2026, 12, 20, 7, 54)),
      'Chart padha gaya: 7:54 AM · 20-12-2026',
    );
  });
}
