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
}
