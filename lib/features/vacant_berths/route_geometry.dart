import 'dart:math' as math;
import 'dart:ui' show Offset;

/// Geometry for drawing a route on a canvas: a smooth path from the station
/// points, a position at a distance along it, and coach positions behind the
/// engine. Pure maths, so it can be tested without a widget or a map.
class RouteGeometry {
  const RouteGeometry._();

  /// Catmull-Rom through the points, so the line curves instead of kinking.
  static List<Offset> smooth(List<Offset> points, {int samples = 12}) {
    if (points.length < 2) {
      return List<Offset>.of(points);
    }
    final List<Offset> out = <Offset>[points.first];
    for (int i = 0; i < points.length - 1; i++) {
      final Offset p0 = points[i == 0 ? 0 : i - 1];
      final Offset p1 = points[i];
      final Offset p2 = points[i + 1];
      final Offset p3 =
          points[i + 2 >= points.length ? points.length - 1 : i + 2];
      for (int s = 1; s <= samples; s++) {
        final double t = s / samples;
        out.add(_catmullRom(p0, p1, p2, p3, t));
      }
    }
    return out;
  }

  static Offset _catmullRom(
    Offset p0,
    Offset p1,
    Offset p2,
    Offset p3,
    double t,
  ) {
    final double t2 = t * t;
    final double t3 = t2 * t;
    final double x =
        0.5 *
        ((2 * p1.dx) +
            (-p0.dx + p2.dx) * t +
            (2 * p0.dx - 5 * p1.dx + 4 * p2.dx - p3.dx) * t2 +
            (-p0.dx + 3 * p1.dx - 3 * p2.dx + p3.dx) * t3);
    final double y =
        0.5 *
        ((2 * p1.dy) +
            (-p0.dy + p2.dy) * t +
            (2 * p0.dy - 5 * p1.dy + 4 * p2.dy - p3.dy) * t2 +
            (-p0.dy + 3 * p1.dy - 3 * p2.dy + p3.dy) * t3);
    return Offset(x, y);
  }

  /// Total length of a polyline.
  static double length(List<Offset> path) {
    double total = 0;
    for (int i = 1; i < path.length; i++) {
      total += (path[i] - path[i - 1]).distance;
    }
    return total;
  }

  /// The point [distance] along the path, and the direction there.
  static ({Offset point, double angle})? at(
    List<Offset> path,
    double distance,
  ) {
    if (path.length < 2) {
      return null;
    }
    double walked = 0;
    for (int i = 1; i < path.length; i++) {
      final Offset a = path[i - 1];
      final Offset b = path[i];
      final double seg = (b - a).distance;
      if (seg == 0) {
        continue;
      }
      if (walked + seg >= distance) {
        final double t = ((distance - walked) / seg).clamp(0.0, 1.0);
        return (
          point: Offset.lerp(a, b, t)!,
          angle: math.atan2(b.dy - a.dy, b.dx - a.dx),
        );
      }
      walked += seg;
    }
    final Offset a = path[path.length - 2];
    final Offset b = path.last;
    return (point: b, angle: math.atan2(b.dy - a.dy, b.dx - a.dx));
  }

  /// Where each coach sits: [count] coaches, [gap] apart, behind the engine.
  static List<Offset> coaches(
    List<Offset> path, {
    required double engineDistance,
    required int count,
    required double gap,
  }) {
    final List<Offset> out = <Offset>[];
    for (int i = 1; i <= count; i++) {
      final double at = engineDistance - gap * i;
      if (at < 0) {
        break;
      }
      final ({Offset point, double angle})? here = RouteGeometry.at(path, at);
      if (here == null) {
        break;
      }
      out.add(here.point);
    }
    return out;
  }
}
