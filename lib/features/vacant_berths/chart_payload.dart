import 'dart:convert';

import 'models.dart';

/// One berth as the chart page reported it.
class ChartBerthRecord {
  const ChartBerthRecord({
    required this.coach,
    this.number,
    this.type,
    this.occupancy = Occupancy.unknown,
    this.fromCode,
    this.toCode,
  });

  final String coach;
  final int? number;
  final String? type;
  final Occupancy occupancy;
  final String? fromCode;
  final String? toCode;
}

class ChartPayloadError implements Exception {
  const ChartPayloadError(this.message);

  final String message;

  @override
  String toString() => 'ChartPayloadError: $message';
}

/// Reads the chart JSON that the WebView hands back.
///
/// Two rules, both tested:
///   1. **Privacy first.** Any field that could identify a passenger is dropped
///      before anything else looks at it: names, ages, gender, PNR, mobile,
///      email, address. Only occupancy and station codes survive.
///   2. **Never guess.** `occupancy: false` is vacant, `true` is occupied,
///      anything else (missing, null, a string we do not know) is unknown, and
///      unknown is never shown as a seat.
class ChartPayload {
  const ChartPayload({
    required this.records,
    required this.droppedPersonalFields,
  });

  final List<ChartBerthRecord> records;

  /// Which personal-looking fields were thrown away, so the screen can say that
  /// it did so without ever showing their values.
  final List<String> droppedPersonalFields;

  static const List<String> _personalMarkers = <String>[
    'name',
    'age',
    'gender',
    'sex',
    'pnr',
    'mobile',
    'phone',
    'email',
    'address',
    'passenger',
    'dob',
    'birth',
    'aadhaar',
    'idproof',
    'user',
  ];

  static bool _isPersonal(String key) {
    final String lower = key.toLowerCase();
    return _personalMarkers.any((String m) => lower.contains(m));
  }

  static ChartPayload parse(String text) {
    if (text.trim().isEmpty) {
      throw const ChartPayloadError('The chart page sent nothing back.');
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(text);
    } on FormatException {
      throw const ChartPayloadError('The chart page did not send JSON.');
    }

    final List<ChartBerthRecord> records = <ChartBerthRecord>[];
    final Set<String> dropped = <String>{};
    _walk(decoded, records, dropped);

    return ChartPayload(
      records: records,
      droppedPersonalFields: dropped.toList(growable: false)..sort(),
    );
  }

  static void _walk(
    Object? node,
    List<ChartBerthRecord> records,
    Set<String> dropped,
  ) {
    if (node is List<dynamic>) {
      for (final Object? item in node) {
        _walk(item, records, dropped);
      }
      return;
    }
    if (node is! Map<String, dynamic>) {
      return;
    }

    for (final String key in node.keys) {
      if (_isPersonal(key)) {
        dropped.add(key);
      }
    }

    final ChartBerthRecord? record = _asBerth(node);
    if (record != null) {
      records.add(record);
    }
    for (final Object? value in node.values) {
      if (value is Map<String, dynamic> || value is List<dynamic>) {
        _walk(value, records, dropped);
      }
    }
  }

  /// Turns one map into a berth record when it looks like one. Anything
  /// personal is ignored here even if it slipped through.
  static ChartBerthRecord? _asBerth(Map<String, dynamic> node) {
    String? coach;
    int? number;
    String? type;
    Occupancy occupancy = Occupancy.unknown;
    String? from;
    String? to;
    bool sawOccupancy = false;

    for (final MapEntry<String, dynamic> entry in node.entries) {
      final String key = entry.key.toLowerCase();
      final Object? value = entry.value;
      if (_isPersonal(key)) {
        continue;
      }
      if (key.contains('coach')) {
        coach ??= value?.toString();
      } else if (key.contains('berthno') ||
          key.contains('berthnumber') ||
          key == 'berth' ||
          key.contains('seatno')) {
        number ??= int.tryParse(value?.toString() ?? '');
      } else if (key.contains('berthtype') || key == 'type') {
        type ??= value?.toString();
      } else if (key.contains('occup') ||
          key.contains('occupied') ||
          key.contains('avail')) {
        sawOccupancy = true;
        occupancy = _occupancyOf(value);
      } else if (key.contains('from') || key.contains('board')) {
        from ??= value?.toString();
      } else if (key.contains('to') || key.contains('dest')) {
        to ??= value?.toString();
      }
    }

    if (coach == null && number == null) {
      return null;
    }
    if (!sawOccupancy) {
      occupancy = Occupancy.unknown;
    }
    return ChartBerthRecord(
      coach: coach ?? '?',
      number: number,
      type: type,
      occupancy: occupancy,
      fromCode: from,
      toCode: to,
    );
  }

  static Occupancy _occupancyOf(Object? value) {
    if (value is bool) {
      return value ? Occupancy.occupied : Occupancy.vacant;
    }
    if (value is String) {
      final String lower = value.toLowerCase().trim();
      if (lower == 'false' || lower == 'vacant' || lower == 'available') {
        return Occupancy.vacant;
      }
      if (lower == 'true' || lower == 'occupied' || lower == 'booked') {
        return Occupancy.occupied;
      }
    }
    if (value is num) {
      if (value == 0) {
        return Occupancy.vacant;
      }
      if (value == 1) {
        return Occupancy.occupied;
      }
    }
    return Occupancy.unknown;
  }
}
