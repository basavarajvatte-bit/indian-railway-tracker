import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/features/vacant_berths/journey_planner.dart';
import 'package:railpath/features/vacant_berths/schedule_fallback.dart';

void main() {
  test('a pass-through station is left out, origin and terminus stay', () {
    const List<StopTime> stops = <StopTime>[
      StopTime(code: 'LTT', day: 1, departure: '11:40'),
      StopTime(code: 'TNA', day: 1, arrival: '12:05', departure: '12:07'),
      StopTime(code: 'PASS', day: 1, arrival: '12:30', departure: '12:30'),
      StopTime(code: 'KYJ', day: 2, arrival: '05:10', departure: '05:15'),
      StopTime(code: 'TVC', day: 2, arrival: '18:40'),
    ];

    final List<StopTime> kept = stoppingStops(stops);

    expect(
        kept.map((StopTime s) => s.code), <String>['LTT', 'TNA', 'KYJ', 'TVC']);
  });

  test('a halt in minutes keeps a station whose times look equal', () {
    const List<StopTime> stops = <StopTime>[
      StopTime(code: 'A', day: 1, departure: '10:00'),
      StopTime(code: 'B', day: 1, arrival: '11:00', departure: '11:00'),
      StopTime(code: 'C', day: 1, arrival: '12:00'),
    ];

    expect(
        stoppingStops(stops).map((StopTime s) => s.code), <String>['A', 'C']);
    expect(
      stoppingStops(stops, haltMinutes: <int?>[null, 2, null])
          .map((StopTime s) => s.code),
      <String>['A', 'B', 'C'],
    );
  });
}
