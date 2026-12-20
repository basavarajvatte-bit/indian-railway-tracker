import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/features/vacant_berths/journey_planner.dart';
import 'package:railpath/features/vacant_berths/schedule_fallback.dart';

void main() {
  test('a station whose times are equal is kept, as 12952 shows', () {
    const List<StopTime> stops = <StopTime>[
      StopTime(code: 'NDLS', day: 1, departure: '16:30'),
      StopTime(code: 'BVI', day: 1, arrival: '07:02', departure: '07:02'),
      StopTime(code: 'ST', day: 2, arrival: '05:11', departure: '05:14'),
      StopTime(code: 'BCT', day: 2, arrival: '08:35'),
    ];
    expect(
      stoppingStops(stops).map((StopTime s) => s.code),
      <String>['NDLS', 'BVI', 'ST', 'BCT'],
    );
  });

  test('a row with no times at all is left out', () {
    const List<StopTime> stops = <StopTime>[
      StopTime(code: 'A', day: 1, departure: '10:00'),
      StopTime(code: 'CABIN', day: 1),
      StopTime(code: 'B', day: 1, arrival: '12:00'),
    ];
    expect(
      stoppingStops(stops).map((StopTime s) => s.code),
      <String>['A', 'B'],
    );
  });

  test('a station with equal times is kept under the safe rule', () {
    const List<StopTime> stops = <StopTime>[
      StopTime(code: 'LTT', day: 1, departure: '11:40'),
      StopTime(code: 'TNA', day: 1, arrival: '12:05', departure: '12:07'),
      StopTime(code: 'PASS', day: 1, arrival: '12:30', departure: '12:30'),
      StopTime(code: 'KYJ', day: 2, arrival: '05:10', departure: '05:15'),
      StopTime(code: 'TVC', day: 2, arrival: '18:40'),
    ];

    final List<StopTime> kept = stoppingStops(stops);

    // PASS has times, so the safe rule keeps it; only empty rows are dropped.
    expect(kept.map((StopTime s) => s.code),
        <String>['LTT', 'TNA', 'PASS', 'KYJ', 'TVC']);
  });

  test('a halt in minutes keeps a station whose times look equal', () {
    const List<StopTime> stops = <StopTime>[
      StopTime(code: 'A', day: 1, departure: '10:00'),
      StopTime(code: 'B', day: 1, arrival: '11:00', departure: '11:00'),
      StopTime(code: 'C', day: 1, arrival: '12:00'),
    ];

    expect(stoppingStops(stops).map((StopTime s) => s.code),
        <String>['A', 'B', 'C']);
    expect(
      stoppingStops(stops, haltMinutes: <int?>[null, 2, null])
          .map((StopTime s) => s.code),
      <String>['A', 'B', 'C'],
    );
  });
}
