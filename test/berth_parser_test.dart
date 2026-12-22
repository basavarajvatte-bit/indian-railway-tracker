import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/features/vacant_berths/berth_parser.dart';

const List<String> route = <String>['LTT', 'TNA', 'CAN', 'KYJ', 'TVC'];

Map<String, dynamic> coach() => <String, dynamic>{
      'coachName': 'S4',
      'bdd': <dynamic>[
        <String, dynamic>{
          'berthNo': 1,
          'berthCode': 'L',
          'from': 'LTT',
          'to': 'TVC',
          'enable': true,
          'cabinCoupeNameNo': 'A',
          'bsd': <dynamic>[
            <String, dynamic>{
              'splitNo': 1,
              'from': 'LTT',
              'to': 'TNA',
              'quota': 'SS',
              'occupancy': false
            },
            <String, dynamic>{
              'splitNo': 2,
              'from': 'TNA',
              'to': 'CAN',
              'quota': 'GN',
              'occupancy': true
            },
            <String, dynamic>{
              'splitNo': 3,
              'from': 'CAN',
              'to': 'KYJ',
              'quota': 'GN',
              'occupancy': true
            },
            <String, dynamic>{
              'splitNo': 4,
              'from': 'KYJ',
              'to': 'TVC',
              'quota': 'GN',
              'occupancy': false
            },
          ],
        },
        <String, dynamic>{
          'berthNo': 2,
          'berthCode': 'R',
          'from': 'LTT',
          'to': 'TVC',
          'enable': true,
          'bsd': <dynamic>[
            <String, dynamic>{
              'splitNo': 1,
              'from': 'LTT',
              'to': 'TVC',
              'quota': 'GN',
              'occupancy': false
            },
          ],
        },
        <String, dynamic>{
          'berthNo': 3,
          'berthCode': 'U',
          'from': 'LTT',
          'to': 'TVC',
          'enable': false,
          'bsd': <dynamic>[
            <String, dynamic>{
              'splitNo': 1,
              'from': 'LTT',
              'to': 'TVC',
              'quota': 'GN',
              'occupancy': false
            },
          ],
        },
        <String, dynamic>{
          'berthNo': 4,
          'berthCode': 'M',
          'from': 'LTT',
          'to': 'TVC',
          'enable': true,
          'bsd': <dynamic>[
            <String, dynamic>{
              'splitNo': 1,
              'from': 'LTT',
              'to': 'TVC',
              'quota': 'GN'
            },
          ],
        },
      ],
    };

void main() {
  final Set<String> halts = route.toSet();

  test('the real shape parses into berths and splits', () {
    final CoachBerths? parsed =
        BerthParser.parseCoach(coach(), halts: halts, classCode: 'SL');
    expect(parsed, isNotNull);
    expect(parsed!.coachName, 'S4');
    expect(parsed.classCode, 'SL');
    expect(parsed.berths, hasLength(4));
    expect(parsed.berths.first.berthNo, 1);
    expect(parsed.berths.first.splits, hasLength(4));
    expect(parsed.berths.first.splits.first.quota, 'SS');
  });

  test('berth types read as words with the code', () {
    expect(berthTypeLabel('L'), 'Lower (L)');
    expect(berthTypeLabel('R'), 'Side Lower (R)');
    expect(berthTypeLabel('P'), 'Side Upper (P)');
    expect(berthTypeLabel('Z'), 'Z');
  });

  test('a berth vacant the whole way gives one segment', () {
    final CoachBerths parsed = BerthParser.parseCoach(coach(), halts: halts)!;
    final List<VacantSegment> segments = BerthParser.vacantWithin(
      parsed.berths[1],
      route: route,
      fromCode: 'LTT',
      toCode: 'TVC',
    );
    expect(segments, hasLength(1));
    expect(segments.single.from, 'LTT');
    expect(segments.single.to, 'TVC');
  });

  test('a berth free only at the ends gives two segments', () {
    final CoachBerths parsed = BerthParser.parseCoach(coach(), halts: halts)!;
    final List<VacantSegment> segments = BerthParser.vacantWithin(
      parsed.berths[0],
      route: route,
      fromCode: 'LTT',
      toCode: 'TVC',
    );
    expect(segments, hasLength(2));
    expect(segments.first.from, 'LTT');
    expect(segments.first.to, 'TNA');
    expect(segments.last.from, 'KYJ');
    expect(segments.last.to, 'TVC');
  });

  test('a disabled berth is never vacant, and unknown occupancy is not vacant',
      () {
    final CoachBerths parsed = BerthParser.parseCoach(coach(), halts: halts)!;
    expect(
      BerthParser.vacantWithin(parsed.berths[2],
          route: route, fromCode: 'LTT', toCode: 'TVC'),
      isEmpty,
    );
    expect(
      BerthParser.vacantWithin(parsed.berths[3],
          route: route, fromCode: 'LTT', toCode: 'TVC'),
      isEmpty,
    );
  });

  test('a split on a station outside the halt list is dropped', () {
    final Map<String, dynamic> payload = coach();
    ((payload['bdd'] as List<dynamic>)[1] as Map<String, dynamic>)['bsd'] =
        <dynamic>[
      <String, dynamic>{
        'splitNo': 1,
        'from': 'XXX',
        'to': 'TVC',
        'quota': 'GN',
        'occupancy': false
      },
    ];
    final CoachBerths parsed = BerthParser.parseCoach(payload, halts: halts)!;
    expect(parsed.berths[1].splits, isEmpty);
    expect(
      BerthParser.vacantWithin(parsed.berths[1],
          route: route, fromCode: 'LTT', toCode: 'TVC'),
      isEmpty,
    );
  });
}
