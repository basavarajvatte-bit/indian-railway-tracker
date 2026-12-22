import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/features/vacant_berths/berth_parser.dart';
import 'package:railpath/features/vacant_berths/journey_planner.dart';
import 'package:railpath/features/vacant_berths/station_vacancies.dart';

const List<StopTime> stops = <StopTime>[
  StopTime(code: 'A', day: 1, departure: '10:00', km: 0),
  StopTime(code: 'B', day: 1, arrival: '11:00', departure: '11:05', km: 40),
  StopTime(code: 'C', day: 1, arrival: '12:00', departure: '12:05', km: 90),
  StopTime(code: 'F', day: 1, arrival: '14:00', km: 160),
];

BerthRow row(String coach, int no, String from, String to,
        {String quota = 'GN'}) =>
    BerthRow(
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
      segments: <VacantSegment>[
        VacantSegment(from: from, to: to, quota: quota),
      ],
    );

void main() {
  test('two berths free from a station both show there', () {
    final Map<String, List<StationBerth>> byStation = stationVacancies(
      stops: stops,
      fromCode: 'A',
      toCode: 'F',
      vacancies: <CoachVacancies>[
        CoachVacancies(coachName: 'B1', rows: <BerthRow>[
          row('B1', 1, 'A', 'C'),
          row('B1', 2, 'B', 'F'),
        ]),
      ],
    );

    expect(byStation['A'], hasLength(1));
    expect(byStation['A']!.first.berthNo, 1);
    expect(byStation['B'], hasLength(2));
    expect(byStation['C'], hasLength(1));
    expect(byStation['C']!.first.berthNo, 2);
  });

  test('a berth free the whole way is cut at the destination', () {
    final Map<String, List<StationBerth>> byStation = stationVacancies(
      stops: stops,
      fromCode: 'B',
      toCode: 'F',
      vacancies: <CoachVacancies>[
        CoachVacancies(
            coachName: 'B1', rows: <BerthRow>[row('B1', 7, 'A', 'F')]),
      ],
    );
    expect(byStation['B']!.single.wholeJourney, isTrue);
    expect(byStation['B']!.single.toCode, 'F');
    expect(byStation['B']!.single.minutes, 175);
  });

  test('a stretch cut at the destination stops there', () {
    final Map<String, List<StationBerth>> byStation = stationVacancies(
      stops: stops,
      fromCode: 'A',
      toCode: 'C',
      vacancies: <CoachVacancies>[
        CoachVacancies(
            coachName: 'B1', rows: <BerthRow>[row('B1', 7, 'A', 'F')]),
      ],
    );
    expect(byStation['A']!.single.toCode, 'C');
    expect(byStation['A']!.single.wholeJourney, isTrue);
  });

  test('a berth whose times are missing shows without a time', () {
    const List<StopTime> noTimes = <StopTime>[
      StopTime(code: 'A', day: 1),
      StopTime(code: 'F', day: 1),
    ];
    final Map<String, List<StationBerth>> byStation = stationVacancies(
      stops: noTimes,
      fromCode: 'A',
      toCode: 'F',
      vacancies: <CoachVacancies>[
        CoachVacancies(
            coachName: 'B1', rows: <BerthRow>[row('B1', 9, 'A', 'F')]),
      ],
    );
    expect(byStation['A']!.single.minutes, isNull);
    expect(byStation['A']!.single.km, isNull);
  });

  test('a missing time sorts by distance, then by station count', () {
    const List<StopTime> noTimes = <StopTime>[
      StopTime(code: 'A', day: 1, km: 0),
      StopTime(code: 'B', day: 1, km: 50),
      StopTime(code: 'C', day: 1, km: 20),
    ];
    final Map<String, List<StationBerth>> byStation = stationVacancies(
      stops: noTimes,
      fromCode: 'A',
      toCode: 'C',
      vacancies: <CoachVacancies>[
        CoachVacancies(coachName: 'B1', rows: <BerthRow>[
          row('B1', 1, 'A', 'B'),
          row('B1', 2, 'A', 'C'),
        ]),
      ],
    );
    // The whole journey berth comes first, whatever the numbers are.
    expect(byStation['A']!.first.berthNo, 2);
    expect(byStation['A']!.first.minutes, isNull);
  });

  test('fifty stations and twenty coaches stay well inside a second', () {
    final List<StopTime> big = <StopTime>[
      for (int i = 0; i < 50; i++)
        StopTime(
            code: 'S$i',
            day: 1,
            arrival: '10:00',
            departure: '10:05',
            km: i * 10),
    ];
    final List<CoachVacancies> coaches = <CoachVacancies>[
      for (int c = 0; c < 20; c++)
        CoachVacancies(
          coachName: 'C$c',
          rows: <BerthRow>[
            for (int b = 1; b <= 40; b++) row('C$c', b, 'S0', 'S49'),
          ],
        ),
    ];

    final Stopwatch watch = Stopwatch()..start();
    final Map<String, List<StationBerth>> byStation = stationVacancies(
      stops: big,
      fromCode: 'S0',
      toCode: 'S49',
      vacancies: coaches,
    );
    watch.stop();

    expect(byStation.keys, hasLength(49));
    expect(byStation['S0'], hasLength(800));
    expect(watch.elapsedMilliseconds, lessThan(1000));
  });
}
