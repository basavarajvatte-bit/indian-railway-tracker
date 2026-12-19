import 'dart:convert';

import 'station_entry.dart';

/// Search over the bundled station list. Runs entirely on the device: no
/// network, no key, no waiting.
///
/// Ranking, strongest first:
///   1. exact station code
///   2. exact city name (every station of that city)
///   3. station name starts with the query
///   4. a word in the name starts with the query
///   5. the query appears anywhere in the name
///   6. the city starts with the query
///   7. spelling tolerated: one typo for short queries, two for longer
/// Ties break on popularity, then on the shorter name.
class StationDirectory {
  StationDirectory._(this._stations, this.version, this.date, this.source);

  final List<StationEntry> _stations;
  final int version;
  final String date;
  final String source;

  /// Spellings and old names people actually type.
  static const Map<String, String> spellingAliases = <String, String>{
    'lakhnau': 'lucknow',
    'lakhnow': 'lucknow',
    'luckhnow': 'lucknow',
    'puna': 'pune',
    'poona': 'pune',
    'bombay': 'mumbai',
    'madras': 'chennai',
    'calcutta': 'kolkata',
    'bangalore': 'bengaluru',
    'banaras': 'varanasi',
    'benares': 'varanasi',
    'allahabad': 'prayagraj',
    'osmanabad': 'dharashiv',
    'trivandrum': 'thiruvananthapuram',
    'mysore': 'mysuru',
    'mangalore': 'mangaluru',
    'belgaum': 'belagavi',
    'hubli': 'hubballi',
    'calicut': 'kozhikode',
    'vizag': 'visakhapatnam',
    'trichy': 'tiruchirappalli',
    'gurgaon': 'gurugram',
    'dilli': 'delhi',
    'bengaluru': 'bengaluru',
  };

  /// Stations whose own name does not carry the city, so a city search would
  /// otherwise miss them.
  static const Map<String, List<String>> extraCityStations =
      <String, List<String>>{
        'pune': <String>['PUNE', 'SVJR', 'KK', 'HDP', 'PMP', 'CCH'],
        'mumbai': <String>[
          'CSMT',
          'MMCT',
          'BCT',
          'LTT',
          'DR',
          'ADH',
          'BA',
          'PNVL',
        ],
        'delhi': <String>['NDLS', 'DLI', 'DEE', 'NZM', 'ANDI', 'ANVT', 'SSB'],
        'bengaluru': <String>['SBC', 'YPR', 'KJM', 'BNC', 'BNCE'],
        'chennai': <String>['MAS', 'MSB', 'MMB', 'MS', 'PER'],
        'kolkata': <String>['HWH', 'SDAH', 'KOAA', 'SHM', 'BP'],
      };

  static const List<String> _noiseWords = <String>[
    'junction',
    'jn',
    'rly',
    'railway',
    'station',
    'stn',
    'halt',
  ];

  static StationDirectory fromJson(Map<String, dynamic> json) {
    final List<dynamic> raw = json['stations'] is List<dynamic>
        ? json['stations'] as List<dynamic>
        : <dynamic>[];
    final List<StationEntry> entries = raw
        .whereType<Map<String, dynamic>>()
        .map(StationEntry.fromJson)
        .toList(growable: false);
    return StationDirectory._(
      entries,
      (json['v'] as num?)?.toInt() ?? 1,
      (json['date'] as String?) ?? 'unknown',
      (json['source'] as String?) ?? '',
    );
  }

  static StationDirectory fromJsonString(String source) =>
      fromJson(jsonDecode(source) as Map<String, dynamic>);

  int get count => _stations.length;

  static String _normalise(String input) {
    String text = input.toLowerCase().trim();
    text = text.replaceAll(RegExp(r'[.,()\[\]/\\-]'), ' ');
    for (final String word in _noiseWords) {
      text = text.replaceAll(RegExp('\\b$word\\b'), ' ');
    }
    return text.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// Collapses spelling differences common in Indian station names, so "lakhnau"
  /// and "lucknow" land on the same letters.
  static String _phonetic(String text) {
    String out = text;
    const Map<String, String> rules = <String, String>{
      'ph': 'f',
      'gh': 'g',
      'kh': 'k',
      'th': 't',
      'dh': 'd',
      'bh': 'b',
      'sh': 's',
      'ch': 'c',
      'aa': 'a',
      'ee': 'i',
      'oo': 'u',
      'w': 'v',
      'z': 'j',
      'q': 'k',
      'x': 'ks',
      'y': 'i',
    };
    rules.forEach((String from, String to) => out = out.replaceAll(from, to));
    out = out.replaceAll(RegExp(r'(.)\1+'), r'$1');
    return out;
  }

  static int _editDistance(String a, String b, int max) {
    if ((a.length - b.length).abs() > max) {
      return max + 1;
    }
    final List<int> previous = List<int>.generate(b.length + 1, (int i) => i);
    final List<int> current = List<int>.filled(b.length + 1, 0);
    for (int i = 1; i <= a.length; i++) {
      current[0] = i;
      int rowMin = current[0];
      for (int j = 1; j <= b.length; j++) {
        final int cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
        final int value = <int>[
          current[j - 1] + 1,
          previous[j] + 1,
          previous[j - 1] + cost,
        ].reduce((int x, int y) => x < y ? x : y);
        current[j] = value;
        if (value < rowMin) {
          rowMin = value;
        }
      }
      if (rowMin > max) {
        return max + 1;
      }
      previous.setAll(0, current);
    }
    return previous[b.length];
  }

  /// Every station of a city, most important first.
  List<StationEntry> stationsInCity(String city) {
    final String key = _normalise(city);
    final String canonical = spellingAliases[key] ?? key;
    final Set<String> extras =
        extraCityStations[canonical]?.toSet() ?? <String>{};
    final List<StationEntry> rows = _stations
        .where(
          (StationEntry s) =>
              _normalise(s.city) == canonical || extras.contains(s.code),
        )
        .toList();
    rows.sort(_byImportance);
    return rows;
  }

  static int _byImportance(StationEntry a, StationEntry b) {
    final int byPopularity = b.popularity.compareTo(a.popularity);
    if (byPopularity != 0) {
      return byPopularity;
    }
    final int byLength = a.name.length.compareTo(b.name.length);
    return byLength != 0 ? byLength : a.code.compareTo(b.code);
  }

  /// Search. Returns at most [limit] stations, best first, never duplicated.
  List<StationEntry> search(String query, {int limit = 15}) {
    final String q = _normalise(query);
    if (q.isEmpty) {
      return const <StationEntry>[];
    }
    final String code = query.trim().toUpperCase();
    final String canonicalCity = spellingAliases[q] ?? q;
    final String phoneticQuery = _phonetic(q);
    final int maxDistance = q.length <= 5 ? 1 : 2;

    final Map<String, int> scores = <String, int>{};
    final Map<String, StationEntry> byCode = <String, StationEntry>{};

    void consider(StationEntry station, int score) {
      final int? existing = scores[station.code];
      if (existing == null || score > existing) {
        scores[station.code] = score;
        byCode[station.code] = station;
      }
    }

    for (final StationEntry station in _stations) {
      final String name = _normalise(station.name);
      final String city = _normalise(station.city);

      if (station.code == code) {
        consider(station, 1000);
        continue;
      }
      if (city == canonicalCity) {
        consider(station, 900 + station.popularity);
        continue;
      }
      if (name.startsWith(q)) {
        consider(station, 800 + station.popularity);
        continue;
      }
      if (name.split(' ').any((String word) => word.startsWith(q))) {
        consider(station, 700 + station.popularity);
        continue;
      }
      if (name.contains(q)) {
        consider(station, 600 + station.popularity);
        continue;
      }
      if (city.startsWith(q)) {
        consider(station, 500 + station.popularity);
        continue;
      }
      if (q.length >= 3) {
        final String head = name.length <= q.length + maxDistance
            ? name
            : name.substring(0, q.length + maxDistance);
        if (_editDistance(q, head, maxDistance) <= maxDistance) {
          consider(station, 400 + station.popularity);
          continue;
        }
        if (_phonetic(head).startsWith(phoneticQuery) ||
            _phonetic(name).startsWith(phoneticQuery)) {
          consider(station, 300 + station.popularity);
        }
      }
    }

    final List<StationEntry> results = byCode.values.toList()
      ..sort((StationEntry a, StationEntry b) {
        final int byScore = (scores[b.code] ?? 0).compareTo(
          scores[a.code] ?? 0,
        );
        return byScore != 0 ? byScore : _byImportance(a, b);
      });
    return results.take(limit).toList(growable: false);
  }
}
