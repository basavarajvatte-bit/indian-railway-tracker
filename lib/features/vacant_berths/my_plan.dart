import 'journey_planner.dart';
import 'station_vacancies.dart';

/// One chosen berth, from the station it was picked at to where it runs out.
class PlanLeg {
  const PlanLeg({
    required this.berth,
    required this.fromCode,
    required this.toCode,
  });

  final StationBerth berth;
  final String fromCode;
  final String toCode;
}

/// The berths a passenger has picked, in order.
class MyPlan {
  MyPlan({required this.stops, required this.fromCode, required this.toCode});

  final List<StopTime> stops;
  final String fromCode;
  final String toCode;

  final List<PlanLeg> _legs = <PlanLeg>[];

  List<PlanLeg> get legs => List<PlanLeg>.unmodifiable(_legs);

  /// Where the next berth must start: the end of the last leg, or the journey's
  /// own boarding station when nothing is chosen yet.
  String get nextFromCode => _legs.isEmpty ? fromCode : _legs.last.toCode;

  bool get isEmpty => _legs.isEmpty;

  int _indexOf(String code) => stops.indexWhere((StopTime s) => s.code == code);

  /// Adds a leg, unless it starts before the last one ends.
  bool add(PlanLeg leg) {
    final int from = _indexOf(leg.fromCode);
    final int to = _indexOf(leg.toCode);
    if (from < 0 || to < 0 || to <= from) {
      return false;
    }
    if (_legs.isNotEmpty) {
      final int lastEnd = _indexOf(_legs.last.toCode);
      if (from < lastEnd) {
        return false;
      }
    }
    _legs.add(leg);
    return true;
  }

  /// Removes the last leg. False when there is nothing to undo.
  bool undo() {
    if (_legs.isEmpty) {
      return false;
    }
    _legs.removeLast();
    return true;
  }

  bool isComplete(String destinationCode) =>
      _legs.isNotEmpty && _legs.last.toCode == destinationCode;

  /// The stretches between one leg and the next, where nothing is chosen.
  List<({String from, String to})> gaps() {
    final List<({String from, String to})> out = <({String from, String to})>[];
    String expected = fromCode;
    for (final PlanLeg leg in _legs) {
      if (leg.fromCode != expected) {
        out.add((from: expected, to: leg.fromCode));
      }
      expected = leg.toCode;
    }
    if (_legs.isNotEmpty && expected != toCode) {
      out.add((from: expected, to: toCode));
    }
    return out;
  }
}
