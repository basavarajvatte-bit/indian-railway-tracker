import 'journey_planner.dart';

/// Pure helpers for the route picker, so the rules can be tested without a
/// widget.
class RoutePicker {
  const RoutePicker._();

  /// Stops whose name or code matches [query]. Empty query returns everything.
  static List<StopTime> filter(
    List<StopTime> stops,
    String query, {
    Map<String, String> names = const <String, String>{},
  }) {
    final String q = query.trim().toLowerCase();
    if (q.isEmpty) {
      return stops;
    }
    return stops
        .where((StopTime stop) {
          final String name = (names[stop.code] ?? '').toLowerCase();
          return stop.code.toLowerCase().contains(q) || name.contains(q);
        })
        .toList(growable: false);
  }

  /// A destination must come after the boarding station on this train.
  static bool canBeDestination(
    List<StopTime> stops,
    String? fromCode,
    String code,
  ) {
    if (fromCode == null) {
      return false;
    }
    final int from = stops.indexWhere((StopTime s) => s.code == fromCode);
    final int to = stops.indexWhere((StopTime s) => s.code == code);
    if (from < 0 || to < 0) {
      return false;
    }
    return to > from;
  }
}
