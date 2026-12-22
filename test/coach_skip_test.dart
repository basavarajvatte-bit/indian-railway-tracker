import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/features/vacant_berths/chart_coaches.dart';

const List<ChartCoach> coaches = <ChartCoach>[
  ChartCoach(name: 'S1', classCode: 'SL', vacantBerths: 10),
  ChartCoach(name: 'B1', classCode: '3A', vacantBerths: 20),
  ChartCoach(name: 'A1', classCode: '2A', vacantBerths: 5),
  ChartCoach(name: 'C1', classCode: 'CC', vacantBerths: 7),
];

void main() {
  test('sleeper coaches are skipped by default', () {
    final List<ChartCoach> readable = readableCoaches(
      coaches,
      seeSleeper: false,
    );
    expect(readable.map((ChartCoach c) => c.name), <String>['B1', 'A1', 'C1']);
    expect(skippedCoaches(coaches, seeSleeper: false), <String>['S1']);
  });

  test('the switch makes sleeper readable again', () {
    final List<ChartCoach> readable = readableCoaches(
      coaches,
      seeSleeper: true,
    );
    expect(readable, hasLength(4));
    expect(skippedCoaches(coaches, seeSleeper: true), isEmpty);
  });

  test('the class decides, not the coach name', () {
    const List<ChartCoach> odd = <ChartCoach>[
      ChartCoach(name: 'S9', classCode: '3A', vacantBerths: 1),
      ChartCoach(name: 'B7', classCode: 'SL', vacantBerths: 1),
    ];
    expect(
      readableCoaches(odd, seeSleeper: false).map((ChartCoach c) => c.name),
      <String>['S9'],
    );
    expect(skippedCoaches(odd, seeSleeper: false), <String>['B7']);
  });

  test('First AC is skipped unless its switch is on', () {
    const List<ChartCoach> withFirstAc = <ChartCoach>[
      ChartCoach(name: 'H1', classCode: '1A', vacantBerths: 4),
      ChartCoach(name: 'B1', classCode: '3A', vacantBerths: 20),
    ];

    expect(
      readableCoaches(
        withFirstAc,
        seeSleeper: true,
      ).map((ChartCoach c) => c.name),
      <String>['B1'],
    );
    expect(skippedFirstAc(withFirstAc, seeFirstAc: false), <String>['H1']);

    expect(
      readableCoaches(
        withFirstAc,
        seeSleeper: true,
        seeFirstAc: true,
      ).map((ChartCoach c) => c.name),
      <String>['H1', 'B1'],
    );
    expect(skippedFirstAc(withFirstAc, seeFirstAc: true), isEmpty);
  });

  test('a coach with no class code is not skipped', () {
    const List<ChartCoach> unknown = <ChartCoach>[
      ChartCoach(name: 'X1', vacantBerths: 3),
    ];
    expect(
      readableCoaches(unknown, seeSleeper: true).map((ChartCoach c) => c.name),
      <String>['X1'],
    );
    expect(skippedFirstAc(unknown, seeFirstAc: false), isEmpty);
  });
}
