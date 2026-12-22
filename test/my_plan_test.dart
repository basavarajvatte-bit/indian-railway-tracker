import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/features/vacant_berths/journey_planner.dart';
import 'package:railpath/features/vacant_berths/my_plan.dart';
import 'package:railpath/features/vacant_berths/station_vacancies.dart';

const List<StopTime> stops = <StopTime>[
  StopTime(code: 'A', day: 1, departure: '10:00', km: 0),
  StopTime(code: 'B', day: 1, arrival: '12:00', departure: '12:05', km: 80),
  StopTime(code: 'C', day: 1, arrival: '14:00', departure: '14:05', km: 160),
  StopTime(code: 'D', day: 1, arrival: '16:00', km: 240),
];

StationBerth berth(int no, String from, String to) => StationBerth(
      coachName: 'A2',
      berthNo: no,
      typeName: 'Lower',
      fromCode: from,
      toCode: to,
      minutes: 120,
      km: 80,
      quota: 'GN',
      wholeJourney: false,
      stationCount: 1,
    );

PlanLeg leg(int no, String from, String to) =>
    PlanLeg(berth: berth(no, from, to), fromCode: from, toCode: to);

void main() {
  test('a leg can be added and undone', () {
    final MyPlan plan = MyPlan(stops: stops, fromCode: 'A', toCode: 'D');
    expect(plan.isEmpty, isTrue);
    expect(plan.add(leg(1, 'A', 'B')), isTrue);
    expect(plan.legs, hasLength(1));
    expect(plan.nextFromCode, 'B');

    expect(plan.undo(), isTrue);
    expect(plan.isEmpty, isTrue);
    expect(plan.undo(), isFalse);
  });

  test('legs chain from where the last one ends', () {
    final MyPlan plan = MyPlan(stops: stops, fromCode: 'A', toCode: 'D');
    plan.add(leg(1, 'A', 'B'));
    expect(plan.nextFromCode, 'B');
    expect(plan.add(leg(2, 'B', 'D')), isTrue);
    expect(plan.isComplete('D'), isTrue);
    expect(plan.gaps(), isEmpty);
  });

  test('a leg that starts before the last one ends is refused', () {
    final MyPlan plan = MyPlan(stops: stops, fromCode: 'A', toCode: 'D');
    plan.add(leg(1, 'A', 'C'));
    expect(plan.add(leg(2, 'B', 'D')), isFalse);
    expect(plan.legs, hasLength(1));
  });

  test('a gap between legs is reported', () {
    final MyPlan plan = MyPlan(stops: stops, fromCode: 'A', toCode: 'D');
    plan.add(leg(1, 'A', 'B'));
    plan.add(leg(2, 'C', 'D'));
    expect(plan.gaps(), <({String from, String to})>[(from: 'B', to: 'C')]);
  });

  test('a berth without time or distance keeps null, never zero', () {
    const StationBerth plain = StationBerth(
      coachName: 'B1',
      berthNo: 9,
      typeName: 'Lower',
      fromCode: 'A',
      toCode: 'B',
      minutes: null,
      km: null,
      quota: 'GN',
      wholeJourney: false,
      stationCount: 1,
    );
    expect(plain.minutes, isNull);
    expect(plain.km, isNull);
  });
}
