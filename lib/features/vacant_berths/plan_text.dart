import 'journey_planner.dart';
import 'models.dart';

/// Turns a plan into the simple Hinglish the owner asked for: one numbered line
/// per block, with coach, berth, type, stations and times.
class PlanText {
  const PlanText._();

  /// "Kul safar 9 ghante 40 min. Baithne ko 7 ghante 25 min. Khade rehna 2
  /// ghante 15 min. Seat 2 baar badalni hai."
  static String summary(JourneyPlan plan) {
    final StringBuffer buffer = StringBuffer()
      ..write('Kul safar ${_duration(plan.totalMinutes)}. ')
      ..write('Baithne ko ${_duration(plan.sittingMinutes)}. ')
      ..write('Khade rehna ${_duration(plan.standingMinutes)}. ');
    if (plan.berthChanges == 0) {
      buffer.write('Seat badalne ki zaroorat nahi.');
    } else {
      buffer.write('Seat ${plan.berthChanges} baar badalni hai.');
    }
    return buffer.toString();
  }

  /// One line per step, in order.
  static List<String> steps({
    required JourneyPlan plan,
    required List<StopTime> stops,
    required List<String> stationNames,
  }) {
    final List<String> lines = <String>[];
    int number = 1;
    for (final PlanBlock block in plan.blocks) {
      final String from = _name(stops, stationNames, block.from);
      final String to = _name(stops, stationNames, block.to);
      final String time = _duration(
        _minutesBetween(stops[block.from], stops[block.to]),
      );
      if (block.isSit && block.berth != null) {
        final Berth berth = block.berth!;
        lines.add(
          '$number. $from se $to ($time): dabba ${berth.coach}, berth '
          '${berth.number} (${_typeName(berth.type)}) pe baitho.',
        );
      } else {
        lines.add('$number. $from se $to ($time): khade raho.');
      }
      number++;
    }
    return lines;
  }

  /// Plain text for WhatsApp.
  static String shareText({
    required String trainNumber,
    required String trainName,
    required JourneyPlan plan,
    required List<StopTime> stops,
    required List<String> stationNames,
  }) {
    final StringBuffer buffer = StringBuffer()
      ..writeln('RailPath seat plan — $trainNumber $trainName')
      ..writeln(summary(plan))
      ..writeln();
    for (final String line in steps(
      plan: plan,
      stops: stops,
      stationNames: stationNames,
    )) {
      buffer.writeln(line);
    }
    buffer
      ..writeln()
      ..writeln(
        'Ye sirf chart ke hisab se andaza hai. Berth tabhi use karo jab '
        'uska valid ticket ho ya TTE ne diya ho.',
      );
    return buffer.toString();
  }

  static String _name(List<StopTime> stops, List<String> names, int index) {
    if (index >= 0 && index < names.length && names[index].isNotEmpty) {
      return names[index];
    }
    if (index >= 0 && index < stops.length) {
      return stops[index].code;
    }
    return '?';
  }

  static int _minutesBetween(StopTime from, StopTime to) {
    final int minutes = to.absoluteMinutes - from.absoluteMinutes;
    return minutes > 0 ? minutes : 0;
  }

  static String _duration(int minutes) {
    if (minutes <= 0) {
      return '0 min';
    }
    final int hours = minutes ~/ 60;
    final int rest = minutes % 60;
    if (hours == 0) {
      return '$rest min';
    }
    if (rest == 0) {
      return '$hours ghante';
    }
    return '$hours ghante $rest min';
  }

  static String _typeName(String type) {
    switch (type.toUpperCase()) {
      case 'LB':
        return 'Lower';
      case 'MB':
        return 'Middle';
      case 'UB':
        return 'Upper';
      case 'SL':
        return 'Side Lower';
      case 'SU':
        return 'Side Upper';
      case 'SEAT':
      case 'CC':
        return 'Seat';
      default:
        return type;
    }
  }
}
