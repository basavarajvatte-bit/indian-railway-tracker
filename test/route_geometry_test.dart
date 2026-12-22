import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/features/vacant_berths/route_geometry.dart';

void main() {
  test('a straight line gives the point at that distance', () {
    final List<Offset> path = <Offset>[Offset.zero, const Offset(100, 0)];
    final ({Offset point, double angle})? at = RouteGeometry.at(path, 40);
    expect(at, isNotNull);
    expect(at!.point.dx, closeTo(40, 0.001));
    expect(at.point.dy, closeTo(0, 0.001));
    expect(RouteGeometry.length(path), closeTo(100, 0.001));
  });

  test('coaches sit behind the engine, gap apart, and never off the start', () {
    final List<Offset> path = <Offset>[Offset.zero, const Offset(100, 0)];
    final List<Offset> coaches = RouteGeometry.coaches(
      path,
      engineDistance: 50,
      count: 3,
      gap: 20,
    );
    expect(coaches, hasLength(2));
    expect(coaches.first.dx, closeTo(30, 0.001));
    expect(coaches.last.dx, closeTo(10, 0.001));
  });

  test(
    'a curve bends between the points and still starts and ends on them',
    () {
      final List<Offset> points = <Offset>[
        Offset.zero,
        const Offset(50, 50),
        const Offset(100, 0),
      ];
      final List<Offset> smooth = RouteGeometry.smooth(points, samples: 4);
      expect(smooth.first, points.first);
      expect(smooth.last, points.last);
      expect(smooth.length, greaterThan(points.length));
    },
  );

  test('fewer than two points gives no position, not a guess', () {
    expect(RouteGeometry.at(const <Offset>[], 10), isNull);
    expect(RouteGeometry.at(<Offset>[Offset.zero], 10), isNull);
    expect(
      RouteGeometry.coaches(
        const <Offset>[],
        engineDistance: 10,
        count: 3,
        gap: 5,
      ),
      isEmpty,
    );
  });
}
