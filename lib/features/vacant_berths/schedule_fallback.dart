import '../../models/data_meta.dart';
import 'journey_planner.dart';

/// A train's stop list from somewhere other than the offline pack.
class FallbackSchedule {
  const FallbackSchedule({required this.stops, required this.meta});

  final List<StopTime> stops;
  final DataMeta meta;

  bool get isUsable => stops.length >= 2;
}

/// Reads a schedule that came from the provider through our Worker.
///
/// The provider's schedule shape has NOT been verified field by field, so this
/// parser looks for the things it needs (a station code, times, a day) and
/// gives up honestly when it cannot find them. It never invents a stop.
class ScheduleParser {
  const ScheduleParser._();

  static const List<String> _codeKeys = <String>[
    'stationcode',
    'station_code',
    'stcode',
    'stncode',
    'code',
    'stCode',
  ];
  static const List<String> _arrivalKeys = <String>[
    'arrival',
    'arrivaltime',
    'arrtime',
    'arr',
    'sta',
    'scheduledarrival',
  ];
  static const List<String> _departureKeys = <String>[
    'departure',
    'departuretime',
    'deptime',
    'dep',
    'std',
    'scheduleddeparture',
  ];
  static const List<String> _dayKeys = <String>['day', 'daycount'];
  static const List<String> _arrivalDayKeys = <String>['arrivalday'];
  static const List<String> _departureDayKeys = <String>['departureday'];
  static const List<String> _latKeys = <String>['lat', 'latitude'];
  static const List<String> _lngKeys = <String>[
    'lng',
    'lon',
    'long',
    'longitude',
  ];

  /// A coordinate from the stop itself or from its nested `station` object.
  static double? _double(Map<String, dynamic> node, List<String> keys) {
    for (final String key in keys) {
      final Object? direct = node[key];
      if (direct is num) {
        return direct.toDouble();
      }
      final Object? station = node['station'];
      if (station is Map<String, dynamic>) {
        final Object? nested = station[key];
        if (nested is num) {
          return nested.toDouble();
        }
      }
    }
    return null;
  }

  static const List<String> _kmKeys = <String>['distance', 'distancekm', 'km'];

  /// Null when the payload does not contain a usable stop list.
  static List<StopTime>? parse(Object? payload) {
    final List<Map<String, dynamic>> candidates = <Map<String, dynamic>>[];
    _collect(payload, candidates);
    if (candidates.length < 2) {
      return null;
    }

    final List<StopTime> stops = <StopTime>[];
    for (final Map<String, dynamic> node in candidates) {
      // A stop the train does not halt at cannot be a boarding point, a
      // destination, or a segment of the plan.
      if (node.containsKey('isHalt') && node['isHalt'] != true) {
        continue;
      }
      final String? code = _code(node);
      if (code == null || code.isEmpty) {
        continue;
      }
      final String? arrival = _time(_string(node, _arrivalKeys));
      final String? departure = _time(_string(node, _departureKeys));
      if (arrival == null && departure == null) {
        continue;
      }
      stops.add(
        StopTime(
          lat: _double(node, _latKeys),
          lng: _double(node, _lngKeys),
          code: code.toUpperCase(),
          day:
              _int(node, _departureDayKeys) ??
              _int(node, _arrivalDayKeys) ??
              _int(node, _dayKeys) ??
              1,
          arrival: arrival,
          departure: departure,
          km: _int(node, _kmKeys),
        ),
      );
    }
    return stops.length >= 2 ? stops : null;
  }

  /// Finds the longest list of station-like objects anywhere in the payload.
  static void _collect(Object? node, List<Map<String, dynamic>> best) {
    if (node is List<dynamic>) {
      final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[];
      for (final Object? item in node) {
        if (item is Map<String, dynamic> && _looksLikeStop(item)) {
          rows.add(item);
        }
      }
      if (rows.length > best.length) {
        best
          ..clear()
          ..addAll(rows);
      }
      for (final Object? item in node) {
        if (item is Map<String, dynamic> || item is List<dynamic>) {
          _collect(item, best);
        }
      }
      return;
    }
    if (node is Map<String, dynamic>) {
      for (final Object? value in node.values) {
        if (value is Map<String, dynamic> || value is List<dynamic>) {
          _collect(value, best);
        }
      }
    }
  }

  /// The station code, whether it is flat (`stationCode`) or nested
  /// (`station: {code, name, ...}`) as the provider actually sends it.
  static String? _code(Map<String, dynamic> node) {
    final Object? station = node['station'];
    if (station is Map<String, dynamic>) {
      final Object? code = station['code'];
      if (code != null && code.toString().trim().isNotEmpty) {
        return code.toString();
      }
    }
    return _string(node, _codeKeys);
  }

  /// `data.data.train.coachPosition`, e.g. ENG-SLRD-GEN-S1-... Kept for the
  /// result screen, not shown yet.
  static String? coachPosition(Object? payload) {
    Object? node = payload;
    for (int i = 0; i < 4; i++) {
      if (node is! Map<String, dynamic>) {
        return null;
      }
      final Object? train = node['train'];
      if (train is Map<String, dynamic>) {
        final Object? position = train['coachPosition'];
        if (position is String && position.trim().isNotEmpty) {
          return position;
        }
      }
      node = node['data'];
    }
    return null;
  }

  static bool _looksLikeStop(Map<String, dynamic> node) {
    final String? code = _code(node);
    if (code == null || code.isEmpty) {
      return false;
    }
    return _string(node, _arrivalKeys) != null ||
        _string(node, _departureKeys) != null;
  }

  static String? _string(Map<String, dynamic> node, List<String> keys) {
    for (final MapEntry<String, dynamic> entry in node.entries) {
      final String key = entry.key.toLowerCase();
      if (keys.contains(key)) {
        final Object? value = entry.value;
        if (value is String && value.isNotEmpty) {
          return value;
        }
      }
    }
    return null;
  }

  static int? _int(Map<String, dynamic> node, List<String> keys) {
    for (final MapEntry<String, dynamic> entry in node.entries) {
      final String key = entry.key.toLowerCase();
      if (keys.contains(key)) {
        final Object? value = entry.value;
        if (value is num) {
          return value.toInt();
        }
        if (value is String) {
          return int.tryParse(value.replaceAll(RegExp(r'[^0-9]'), ''));
        }
      }
    }
    return null;
  }

  /// `HH:mm` from whatever the provider sent, or null when it is not a time.
  static String? _time(String? raw) {
    if (raw == null) {
      return null;
    }
    final RegExpMatch? match = RegExp(r'(\d{1,2}):(\d{2})').firstMatch(raw);
    if (match == null) {
      return null;
    }
    final int hour = int.parse(match.group(1)!);
    final int minute = int.parse(match.group(2)!);
    if (hour > 23 || minute > 59) {
      return null;
    }
    return '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
  }
}

/// Only the stations the train actually stops at.
///
/// The first and last stations are always kept. A middle station is kept when it
/// has a halt, which the pack gives as haltMinutes when present, otherwise as a
/// gap between arrival and departure. The pack's halt_minutes column is null for
/// every row of 16345 and 12952, so the time difference is what is used.
List<StopTime> stoppingStops(List<StopTime> stops, {List<int?>? haltMinutes}) {
  if (stops.length <= 2) {
    return stops;
  }
  final List<StopTime> out = <StopTime>[];
  for (int i = 0; i < stops.length; i++) {
    final StopTime stop = stops[i];
    final bool first = i == 0;
    final bool last = i == stops.length - 1;
    final int? halt = haltMinutes != null && i < haltMinutes.length
        ? haltMinutes[i]
        : null;
    if (first || last) {
      out.add(stop);
      continue;
    }
    final String? a = stop.arrival;
    final String? d = stop.departure;
    // Both times and they differ: the train really waits here.
    if (a != null && d != null && a != d) {
      out.add(stop);
      continue;
    }
    // Only one time: the data is incomplete, so keep it rather than drop it.
    if ((a == null) != (d == null)) {
      out.add(stop);
      continue;
    }
    // A halt in minutes also counts, when the pack has it.
    if (halt != null && halt > 0) {
      out.add(stop);
    }
    // Both equal, or both empty: pass-through, dropped.
  }
  return out;
}

/// The offline pack has no distances at all, so a stop list where every km is
/// null is not good enough for the timeline: the Worker is asked once.
bool needsWorkerSchedule(List<StopTime> stops) =>
    stops.isNotEmpty && stops.every((StopTime s) => s.km == null);
