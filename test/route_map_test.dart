import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/features/vacant_berths/india_outline.dart';
import 'package:railpath/features/vacant_berths/journey_planner.dart';
import 'package:railpath/features/vacant_berths/route_geometry.dart';
import 'package:railpath/features/vacant_berths/route_map_screen.dart';

const String outlineJson =
    '{"bbox":[68,8,97,37],"rings":[[[68,8],[97,8],[97,37],[68,37],[68,8]]]}';

void main() {
  test('the outline file is read as it is, and projects inside the box', () {
    final IndiaOutline outline = IndiaOutline.parse(outlineJson);
    expect(outline.bbox, <double>[68, 8, 97, 37]);
    expect(outline.rings, hasLength(1));
    // The south west corner maps to the bottom left of the canvas.
    final point = outline.project(68, 8, 100, 100);
    expect(point.dx, closeTo(0, 0.001));
    expect(point.dy, closeTo(100, 0.001));
  });

  test('stops without coordinates are counted, not drawn', () {
    const List<StopTime> stops = <StopTime>[
      StopTime(code: 'A', day: 1, lat: 19.0, lng: 73.0),
      StopTime(code: 'B', day: 1),
      StopTime(code: 'C', day: 1, lat: 15.0, lng: 75.0),
    ];
    expect(missingCoordinates(stops), 1);
  });

  test('a train with no coordinates at all says so and draws no route', () {
    const List<StopTime> stops = <StopTime>[
      StopTime(code: 'A', day: 1),
      StopTime(code: 'B', day: 1),
    ];
    expect(missingCoordinates(stops), 2);
    expect(RouteGeometry.at(const <Offset>[], 5), isNull);
  });

  test('fewer than two drawable points gives no curve', () {
    const List<Offset> one = <Offset>[Offset(10, 10)];
    expect(RouteGeometry.smooth(one), hasLength(1));
    expect(RouteGeometry.at(one, 1), isNull);
  });
}
