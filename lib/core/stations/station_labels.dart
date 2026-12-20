import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

/// One place that turns a station code into "Name (CODE)".
///
/// The names come from the same bundled file the station picker uses. If a name
/// is missing, only the code is shown: a made-up name would be worse than none.
class StationLabels {
  const StationLabels._();

  static const String assetPath = 'assets/data/stations.json';

  static Map<String, String> _names = <String, String>{};
  static bool _loaded = false;

  static bool get isLoaded => _loaded;

  /// Reads the bundled station list once. Safe to call more than once.
  static Future<void> load() async {
    if (_loaded) {
      return;
    }
    try {
      final String raw = await rootBundle.loadString(assetPath);
      final Object? decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final Object? stations = decoded['stations'];
        if (stations is List<dynamic>) {
          final Map<String, String> names = <String, String>{};
          for (final Object? item in stations) {
            if (item is Map<String, dynamic>) {
              final Object? code = item['c'];
              final Object? name = item['n'];
              if (code is String && name is String && name.trim().isNotEmpty) {
                names[code.toUpperCase()] = name.trim();
              }
            }
          }
          _names = names;
        }
      }
    } on Exception {
      _names = <String, String>{};
    }
    _loaded = true;
  }

  /// For tests: load from raw JSON text instead of the bundle.
  static void loadFromJson(String raw) {
    final Object? decoded = jsonDecode(raw);
    if (decoded is Map<String, dynamic>) {
      final Object? stations = decoded['stations'];
      if (stations is List<dynamic>) {
        final Map<String, String> names = <String, String>{};
        for (final Object? item in stations) {
          if (item is Map<String, dynamic>) {
            final Object? code = item['c'];
            final Object? name = item['n'];
            if (code is String && name is String && name.trim().isNotEmpty) {
              names[code.toUpperCase()] = name.trim();
            }
          }
        }
        _names = names;
      }
    }
    _loaded = true;
  }

  /// "Surat (ST)", or just "ST" when the name is unknown.
  static String label(String code) {
    final String upper = code.trim().toUpperCase();
    if (upper.isEmpty) {
      return '';
    }
    final String? name = _names[upper];
    if (name == null || name.isEmpty) {
      return upper;
    }
    return '$name ($upper)';
  }
}
