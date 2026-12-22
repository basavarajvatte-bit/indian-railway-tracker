import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/features/vacant_berths/journey_planner.dart';
import 'package:railpath/features/vacant_berths/schedule_fallback.dart';

void main() {
  test('reads a stop list out of a provider payload', () {
    // SYNTHETIC values, shape only.
    final Map<String, dynamic> payload = <String, dynamic>{
      'train': <String, dynamic>{'number': '22159'},
      'schedule': <dynamic>[
        <String, dynamic>{
          'stationCode': 'CSMT',
          'departure': '12:45',
          'day': 1,
        },
        <String, dynamic>{'stationCode': 'SUR', 'arrival': '19:55', 'day': 1},
      ],
    };

    final List<StopTime>? stops = ScheduleParser.parse(payload);

    expect(stops, isNotNull);
    expect(stops!, hasLength(2));
    expect(stops.first.code, 'CSMT');
    expect(stops.first.departure, '12:45');
    expect(stops.last.arrival, '19:55');
  });

  test('takes a full time stamp down to HH:mm', () {
    final Map<String, dynamic> payload = <String, dynamic>{
      'stops': <dynamic>[
        <String, dynamic>{
          'stCode': 'JAT',
          'depTime': '2026-12-19T09:00:00+05:30',
        },
        <String, dynamic>{'stCode': 'UHP', 'arrTime': '10:40:00'},
      ],
    };

    final List<StopTime> stops = ScheduleParser.parse(payload)!;
    expect(stops.first.departure, '09:00');
    expect(stops.last.arrival, '10:40');
  });

  test('reads the real nested shape: data.data.route[].station.code', () {
    // Shape taken from a real Worker answer; values SYNTHETIC.
    final Map<String, dynamic> payload = <String, dynamic>{
      'data': <String, dynamic>{
        'data': <String, dynamic>{
          'train': <String, dynamic>{
            'coachPosition': 'ENG-SLRD-GEN-S1-S2',
          },
          'route': <dynamic>[
            <String, dynamic>{
              'sequence': 1,
              'station': <String, dynamic>{'code': 'SUR', 'name': 'Solapur'},
              'isHalt': true,
              'departure': '20:00',
              'departureDay': 1,
            },
            <String, dynamic>{
              'sequence': 2,
              'station': <String, dynamic>{'code': 'KOU', 'name': 'Kurduvadi'},
              'isHalt': true,
              'arrival': '06:24',
              'arrivalDay': 2,
              'departure': '06:25',
              'departureDay': 2,
            },
          ],
        },
      },
    };

    final List<StopTime> stops = ScheduleParser.parse(payload)!;

    expect(stops, hasLength(2));
    expect(stops.first.code, 'SUR');
    expect(stops.first.departure, '20:00');
    expect(stops.first.day, 1);
    expect(stops.last.code, 'KOU');
    expect(stops.last.arrival, '06:24');
    expect(stops.last.day, 2);
    expect(ScheduleParser.coachPosition(payload), 'ENG-SLRD-GEN-S1-S2');
  });

  test('a stop the train does not halt at is left out', () {
    final Map<String, dynamic> payload = <String, dynamic>{
      'route': <dynamic>[
        <String, dynamic>{
          'station': <String, dynamic>{'code': 'SUR'},
          'isHalt': true,
          'departure': '20:00',
          'departureDay': 1,
        },
        <String, dynamic>{
          'station': <String, dynamic>{'code': 'MID'},
          'isHalt': false,
          'arrival': '23:00',
          'arrivalDay': 1,
        },
        <String, dynamic>{
          'station': <String, dynamic>{'code': 'KOU'},
          'isHalt': true,
          'arrival': '06:24',
          'arrivalDay': 2,
        },
      ],
    };

    final List<StopTime> stops = ScheduleParser.parse(payload)!;
    expect(stops.map((StopTime s) => s.code), <String>['SUR', 'KOU']);
  });

  test('a two day run gives the right origin date for a boarding at day 2', () {
    final DateTime origin = JourneyPlanner.originDate(
      boardingDate: DateTime(2026, 12, 20),
      boardingDay: 2,
    );
    expect(origin, DateTime(2026, 12, 19));
  });

  test('coordinates come from station.lat and station.lng, or stay null', () {
    final Map<String, dynamic> payload = <String, dynamic>{
      'route': <dynamic>[
        <String, dynamic>{
          'station': <String, dynamic>{
            'code': 'SUR',
            'lat': 17.6599,
            'lng': 75.9064
          },
          'isHalt': true,
          'departure': '20:00',
          'departureDay': 1,
        },
        <String, dynamic>{
          'station': <String, dynamic>{'code': 'KOU'},
          'isHalt': true,
          'arrival': '06:24',
          'arrivalDay': 2,
        },
      ],
    };

    final List<StopTime> stops = ScheduleParser.parse(payload)!;
    expect(stops.first.lat, closeTo(17.6599, 0.0001));
    expect(stops.first.lng, closeTo(75.9064, 0.0001));
    // No coordinates in the payload: null, never a guess.
    expect(stops.last.lat, isNull);
    expect(stops.last.lng, isNull);
  });

  test('a payload without stops returns null instead of a guess', () {
    expect(ScheduleParser.parse(<String, dynamic>{'error': 'nope'}), isNull);
    expect(ScheduleParser.parse(null), isNull);
    expect(ScheduleParser.parse(<dynamic>[]), isNull);
  });

  test('stops without times are dropped, not filled in', () {
    final Map<String, dynamic> payload = <String, dynamic>{
      'stops': <dynamic>[
        <String, dynamic>{'stationCode': 'AAA', 'departure': '10:00'},
        <String, dynamic>{'stationCode': 'BBB'},
        <String, dynamic>{'stationCode': 'CCC', 'arrival': '12:00'},
      ],
    };

    final List<StopTime> stops = ScheduleParser.parse(payload)!;
    expect(stops.map((StopTime s) => s.code), <String>['AAA', 'CCC']);
  });

  test('distance lands in km, and a missing distance stays null', () {
    final Map<String, dynamic> payload = <String, dynamic>{
      'route': <dynamic>[
        <String, dynamic>{
          'station': <String, dynamic>{'code': 'SUR'},
          'isHalt': true,
          'departure': '20:00',
          'departureDay': 1,
          'distance': 0,
        },
        <String, dynamic>{
          'station': <String, dynamic>{'code': 'KOU'},
          'isHalt': true,
          'arrival': '06:24',
          'arrivalDay': 2,
          'distance': 145.0,
        },
        <String, dynamic>{
          'station': <String, dynamic>{'code': 'TVC'},
          'isHalt': true,
          'arrival': '18:40',
          'arrivalDay': 2,
        },
      ],
    };

    final List<StopTime> stops = ScheduleParser.parse(payload)!;
    expect(stops.first.km, 0);
    expect(stops[1].km, 145);
    expect(stops.last.km, isNull, reason: 'no distance means null, not zero');
  });
}
