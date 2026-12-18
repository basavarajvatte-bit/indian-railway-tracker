import 'data_meta.dart';

class Station {
  const Station({
    required this.code,
    required this.name,
    required this.meta,
    this.latitude,
    this.longitude,
  });

  /// Indian Railways station code, upper case, e.g. `NDLS`.
  final String code;
  final String name;
  final double? latitude;
  final double? longitude;
  final DataMeta meta;

  bool get hasLocation => latitude != null && longitude != null;

  factory Station.fromJson(Map<String, dynamic> json) => Station(
        code: (json['code'] as String).toUpperCase(),
        name: json['name'] as String,
        latitude: (json['latitude'] as num?)?.toDouble(),
        longitude: (json['longitude'] as num?)?.toDouble(),
        meta: DataMeta.fromJson(json['meta'] as Map<String, dynamic>),
      );
}
