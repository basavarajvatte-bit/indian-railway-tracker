import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/features/vacant_berths/journey_planner.dart';
import 'package:railpath/features/vacant_berths/schedule_fallback.dart';

void main() {
  test('a pack list with no distances asks the Worker once', () {
    const List<StopTime> fromPack = <StopTime>[
      StopTime(code: 'SUR', day: 1, departure: '20:00'),
      StopTime(code: 'KOU', day: 2, arrival: '06:24'),
    ];
    expect(needsWorkerSchedule(fromPack), isTrue);
  });

  test('a list that already has a distance is used as it is', () {
    const List<StopTime> withKm = <StopTime>[
      StopTime(code: 'SUR', day: 1, departure: '20:00', km: 0),
      StopTime(code: 'KOU', day: 2, arrival: '06:24', km: 145),
    ];
    expect(needsWorkerSchedule(withKm), isFalse);
  });

  test('an empty list asks nothing', () {
    expect(needsWorkerSchedule(const <StopTime>[]), isFalse);
  });
}
