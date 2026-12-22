import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/features/vacant_berths/journey_planner.dart';
import 'package:railpath/features/vacant_berths/schedule_fallback.dart';

StopTime s(String code, [String? a, String? d]) =>
    StopTime(code: code, day: 1, arrival: a, departure: d);

const List<String> list12952 = <String>[
  'NDLS',
  'KOTA',
  'RTM',
  'BRC',
  'ST',
  'BCT',
];

const List<String> list16345 = <String>[
  'LTT',
  'TNA',
  'PNVL',
  'ROHA',
  'CHI',
  'RN',
  'KUDL',
  'THVM',
  'KRMI',
  'MAO',
  'CNO',
  'KAWR',
  'KT',
  'MRDW',
  'BTJL',
  'BYNR',
  'KUDA',
  'UD',
  'SL',
  'MAJN',
  'KGQ',
  'KZE',
  'CHV',
  'PAY',
  'KPQ',
  'CAN',
  'TLY',
  'BDJ',
  'CLT',
  'PGI',
  'TIR',
  'KTU',
  'SRR',
  'TCR',
  'AWY',
  'ERS',
  'SRTL',
  'ALLP',
  'AMPA',
  'HAD',
  'KYJ',
  'KPY',
  'QLN',
  'VAK',
  'TVC',
];

void main() {
  test('12952 keeps exactly its six real stops', () {
    final List<StopTime> stops = <StopTime>[
      s('NDLS', null, '16:30'),
      s('NZM', '16:34', '16:34'),
      s('BVI', '08:13', '08:13'),
      s('KOTA', '20:55', '21:05'),
      s('RTM', '23:56', '23:59'),
      s('BRC', '03:24', '03:40'),
      s('ST', '05:11', '05:14'),
      s('BCT', '08:35', null),
    ];

    final List<String> kept = stoppingStops(stops)
        .map((StopTime x) => x.code)
        .toList();

    expect(kept, list12952);
    expect(kept, isNot(contains('NZM')));
    expect(kept, isNot(contains('BVI')));
  });

  test('16345 keeps exactly its forty five real stops', () {
    final List<StopTime> stops = <StopTime>[
      s('LTT', null, '11:40'),
      s('VVH', '11:42', '11:42'),
      for (final String code in list16345.skip(1).take(list16345.length - 2))
        s(code, '10:00', '10:02'),
      s('TVC', '18:40', null),
    ];

    expect(
      stoppingStops(stops).map((StopTime x) => x.code).toList(),
      list16345,
    );
  });

  test('a row with one missing time is kept, not guessed away', () {
    final List<StopTime> stops = <StopTime>[
      s('A', null, '10:00'),
      s('B', '11:00', null),
      s('C', null, null),
      s('D', '12:00'),
    ];
    expect(stoppingStops(stops).map((StopTime x) => x.code).toList(), <String>[
      'A',
      'B',
      'D',
    ]);
  });
}
