import 'dart:convert';
import 'dart:ui' show Offset;

/// Reads assets/data/india_outline.json (made with Natural Earth). Only reads
/// it: nothing here adds or changes any geography.
class IndiaOutline {
  const IndiaOutline({required this.bbox, required this.rings});

  final List<double> bbox;
  final List<List<List<double>>> rings;

  static IndiaOutline parse(String raw) {
    final Object? decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('outline must be an object');
    }
    final Object? box = decoded['bbox'];
    final Object? ringList = decoded['rings'];
    if (box is! List<dynamic> || ringList is! List<dynamic>) {
      throw const FormatException('outline needs bbox and rings');
    }
    return IndiaOutline(
      bbox: box
          .map((Object? v) => (v as num).toDouble())
          .toList(growable: false),
      rings: ringList
          .map(
            (Object? ring) => (ring as List<dynamic>)
                .map(
                  (Object? point) => (point as List<dynamic>)
                      .map((Object? v) => (v as num).toDouble())
                      .toList(growable: false),
                )
                .toList(growable: false),
          )
          .toList(growable: false),
    );
  }

  Offset project(double lon, double lat, double width, double height) {
    final double spanLon = (bbox[2] - bbox[0]) == 0 ? 1 : bbox[2] - bbox[0];
    final double spanLat = (bbox[3] - bbox[1]) == 0 ? 1 : bbox[3] - bbox[1];
    return Offset(
      (lon - bbox[0]) / spanLon * width,
      (bbox[3] - lat) / spanLat * height,
    );
  }
}
