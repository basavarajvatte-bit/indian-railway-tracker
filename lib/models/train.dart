import 'data_meta.dart';

/// A train as it appears in search results. Reference data, not live status.
class Train {
  const Train({
    required this.number,
    required this.name,
    required this.category,
    required this.fromCode,
    required this.toCode,
    required this.departure,
    required this.arrival,
    required this.runningDays,
    required this.meta,
  });

  final String number;
  final String name;

  /// e.g. Rajdhani, Shatabdi, Vande Bharat, Express, Passenger.
  final String category;
  final String fromCode;
  final String toCode;

  /// Scheduled times in `HH:mm`, 24-hour, in the train's own local time.
  final String departure;
  final String arrival;

  /// ISO weekday numbers, 1 = Monday .. 7 = Sunday.
  final List<int> runningDays;
  final DataMeta meta;

  factory Train.fromJson(Map<String, dynamic> json) => Train(
        number: json['number'] as String,
        name: json['name'] as String,
        category: json['category'] as String? ?? 'Unknown',
        fromCode: json['fromCode'] as String,
        toCode: json['toCode'] as String,
        departure: json['departure'] as String? ?? '--:--',
        arrival: json['arrival'] as String? ?? '--:--',
        runningDays: (json['runningDays'] as List<dynamic>? ?? <dynamic>[])
            .map((dynamic d) => d as int)
            .toList(growable: false),
        meta: DataMeta.fromJson(json['meta'] as Map<String, dynamic>),
      );
}
