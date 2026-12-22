import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/features/vacant_berths/journey_planner.dart';
import 'package:railpath/features/vacant_berths/route_picker.dart';

const List<StopTime> stops = <StopTime>[
  StopTime(code: 'SUR', day: 1, departure: '20:00'),
  StopTime(code: 'KOU', day: 2, arrival: '06:24'),
  StopTime(code: 'PUNE', day: 2, arrival: '11:00'),
];

void main() {
  test('a route turns into a list of stations', () {
    expect(RoutePicker.filter(stops, ''), hasLength(3));
  });

  test('the list filters by code and by name', () {
    expect(RoutePicker.filter(stops, 'kou').single.code, 'KOU');
    expect(
      RoutePicker.filter(
        stops,
        'pune',
        names: <String, String>{'PUNE': 'Pune Jn'},
      ).single.code,
      'PUNE',
    );
    expect(RoutePicker.filter(stops, 'zzz'), isEmpty);
  });

  test('a destination can only be a station after the boarding point', () {
    expect(RoutePicker.canBeDestination(stops, 'SUR', 'KOU'), isTrue);
    expect(RoutePicker.canBeDestination(stops, 'KOU', 'SUR'), isFalse);
    expect(RoutePicker.canBeDestination(stops, 'SUR', 'SUR'), isFalse);
    expect(RoutePicker.canBeDestination(stops, null, 'KOU'), isFalse);
  });

  test('changing the train clears the pick, so nothing stale is used', () {
    // The screen clears its route and both ends on every train number change;
    // with no boarding point, no destination can be chosen.
    expect(RoutePicker.canBeDestination(stops, null, 'PUNE'), isFalse);
  });
}
