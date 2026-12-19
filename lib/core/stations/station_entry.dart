import 'package:flutter/foundation.dart';

/// One station, as it comes from the bundled data file.
@immutable
class StationEntry {
  const StationEntry({
    required this.code,
    required this.name,
    required this.city,
    this.state,
    this.zone,
    this.popularity = 1,
  });

  final String code;
  final String name;
  final String city;
  final String? state;
  final String? zone;

  /// 1..10, a heuristic from the station name (junction, central, terminus).
  /// It only orders results; it is not passenger data.
  final int popularity;

  factory StationEntry.fromJson(Map<String, dynamic> json) => StationEntry(
        code: (json['c'] as String).toUpperCase(),
        name: json['n'] as String,
        city: (json['ci'] as String?) ?? '',
        state: json['st'] as String?,
        zone: json['z'] as String?,
        popularity: (json['p'] as num?)?.toInt() ?? 1,
      );

  @override
  bool operator ==(Object other) => other is StationEntry && other.code == code;

  @override
  int get hashCode => code.hashCode;
}
