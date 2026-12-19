import 'dart:io';

import 'package:sqlite3/sqlite3.dart';

import '../../models/data_meta.dart';
import '../../models/stop.dart';
import '../../models/station.dart';
import '../../models/train.dart';
import '../../models/trains_between.dart';

class PackException implements Exception {
  const PackException(this.message);

  final String message;

  @override
  String toString() => 'PackException: $message';
}

/// What the pack says about itself. Shown in the UI so a user can see how old
/// the timetable is.
class RailPackMeta {
  const RailPackMeta({
    required this.snapshotDate,
    required this.licence,
    required this.attribution,
    required this.sourceUrl,
    required this.trains,
    required this.stops,
    required this.stations,
  });

  final String snapshotDate;
  final String licence;
  final String attribution;
  final String sourceUrl;
  final int trains;
  final int stops;
  final int stations;

  String get sourceLabel => 'data.gov.in snapshot $snapshotDate';
}

/// Read-only access to the offline timetable pack.
///
/// The pack is a plain SQLite file built by `scripts/build_railpack.py`. This
/// class never writes to it, so a corrupt or partial file cannot be made worse.
class RailPack {
  RailPack._(this._db, this.meta);

  final Database _db;
  final RailPackMeta meta;

  /// Provenance attached to every train and station read from the pack.
  DataMeta get dataMeta => DataMeta(
    source: meta.sourceLabel,
    kind: DataKind.scheduled,
    fetchedAt: _snapshotDate(),
    confidence: Confidence.medium,
  );

  DateTime _snapshotDate() {
    final DateTime? parsed = DateTime.tryParse(meta.snapshotDate);
    return (parsed ?? DateTime.utc(1970)).toUtc();
  }

  static RailPack open(File file) {
    if (!file.existsSync()) {
      throw PackException('No timetable pack at ${file.path}');
    }
    final Database db = sqlite3.open(file.path, mode: OpenMode.readOnly);
    try {
      final Map<String, String> values = <String, String>{};
      final ResultSet rows = db.select('SELECT key, value FROM meta');
      for (final Row row in rows) {
        values[row['key'] as String] = row['value'] as String;
      }
      if (!values.containsKey('snapshot_date')) {
        throw const PackException(
          'Pack has no snapshot date in its meta table',
        );
      }
      return RailPack._(
        db,
        RailPackMeta(
          snapshotDate: values['snapshot_date']!,
          licence: values['licence'] ?? 'unknown',
          attribution: values['attribution'] ?? '',
          sourceUrl: values['source_url'] ?? '',
          trains: int.tryParse(values['row_trains'] ?? '') ?? 0,
          stops: int.tryParse(values['row_stops'] ?? '') ?? 0,
          stations: int.tryParse(values['row_stations'] ?? '') ?? 0,
        ),
      );
    } on SqliteException catch (error) {
      db.dispose();
      throw PackException('Pack is not readable: ${error.message}');
    } on PackException {
      db.dispose();
      rethrow;
    }
  }

  /// Search by train number (prefix) or name (contains).
  List<Train> searchTrains(String query, {int limit = 40}) {
    final String q = query.trim();
    if (q.isEmpty) {
      return const <Train>[];
    }
    final ResultSet rows = _db.select(
      '''
      SELECT t.train_no,
             t.train_name,
             t.running_days,
             (SELECT station_code FROM stops WHERE train_no = t.train_no ORDER BY sl_no LIMIT 1) AS from_code,
             (SELECT departure    FROM stops WHERE train_no = t.train_no ORDER BY sl_no LIMIT 1) AS from_dep,
             (SELECT station_code FROM stops WHERE train_no = t.train_no ORDER BY sl_no DESC LIMIT 1) AS to_code,
             (SELECT arrival      FROM stops WHERE train_no = t.train_no ORDER BY sl_no DESC LIMIT 1) AS to_arr
      FROM trains t
      WHERE t.train_no LIKE ?1 OR t.train_name LIKE ?2
      ORDER BY (t.train_no = ?3) DESC, t.train_no
      LIMIT ?4
      ''',
      <Object?>['$q%', '%$q%', q, limit],
    );

    final DataMeta meta = dataMeta;
    return rows
        .map((Row row) {
          return Train(
            number: row['train_no'] as String,
            name: row['train_name'] as String,
            // The pack carries no category, so none is claimed.
            category: '',
            fromCode: (row['from_code'] as String?) ?? '',
            toCode: (row['to_code'] as String?) ?? '',
            departure: (row['from_dep'] as String?) ?? '--:--',
            arrival: (row['to_arr'] as String?) ?? '--:--',
            runningDays: const <int>[],
            meta: meta,
          );
        })
        .toList(growable: false);
  }

  /// Trains that stop at both stations, in the order they leave the first one.
  ///
  /// A train only counts when it stops at [fromCode] *before* [toCode], so a
  /// train running the other way is not offered.
  List<TrainsBetweenResult> trainsBetween(
    String fromCode,
    String toCode, {
    int limit = 60,
  }) {
    final String from = fromCode.trim().toUpperCase();
    final String to = toCode.trim().toUpperCase();
    if (from.isEmpty || to.isEmpty || from == to) {
      return const <TrainsBetweenResult>[];
    }

    final ResultSet rows = _db.select(
      '''
      SELECT t.train_no, t.train_name, t.train_type,
             f.departure AS from_dep, f.day AS from_day,
             l.arrival   AS to_arr,   l.day AS to_day
      FROM stops f
      JOIN stops l ON l.train_no = f.train_no AND l.station_code = ?2
      JOIN trains t ON t.train_no = f.train_no
      WHERE f.station_code = ?1
        AND f.sl_no < l.sl_no
      ORDER BY COALESCE(f.departure, f.arrival, '99:99')
      LIMIT ?3
      ''',
      <Object?>[from, to, limit],
    );

    final DataMeta meta = dataMeta;
    return rows
        .map((Row row) {
          final String? fromDep = row['from_dep'] as String?;
          final String? toArr = row['to_arr'] as String?;
          final int? fromDay = row['from_day'] as int?;
          final int? toDay = row['to_day'] as int?;
          return TrainsBetweenResult(
            train: Train(
              number: row['train_no'] as String,
              name: row['train_name'] as String,
              category: '',
              fromCode: from,
              toCode: to,
              departure: (row['from_dep'] as String?) ?? '--:--',
              arrival: (row['to_arr'] as String?) ?? '--:--',
              runningDays: const <int>[],
              meta: meta,
            ),
            fromDeparture: fromDep,
            toArrival: toArr,
            fromDay: fromDay,
            toDay: toDay,
            trainType: row['train_type'] as String?,
            durationMinutes: TrainsBetweenResult.durationBetween(
              fromDeparture: fromDep,
              toArrival: toArr,
              fromDay: fromDay,
              toDay: toDay,
            ),
          );
        })
        .toList(growable: false);
  }

  /// Every stop on a train's route, in order.
  List<Stop> stopsFor(String trainNumber) {
    final ResultSet rows = _db.select(
      '''
      SELECT sl_no, station_code, station_name, arrival, departure,
             distance_km, halt_minutes, day
      FROM stops
      WHERE train_no = ?1
      ORDER BY sl_no
      ''',
      <Object?>[trainNumber],
    );
    return rows
        .map((Row row) {
          return Stop(
            sequence: row['sl_no'] as int,
            stationCode: row['station_code'] as String,
            stationName: row['station_name'] as String?,
            arrival: row['arrival'] as String?,
            departure: row['departure'] as String?,
            distanceKm: row['distance_km'] as int?,
            haltMinutes: row['halt_minutes'] as int?,
            day: row['day'] as int?,
          );
        })
        .toList(growable: false);
  }

  /// Station search by code (prefix) or name (contains).
  List<Station> searchStations(String query, {int limit = 25}) {
    final String q = query.trim();
    if (q.isEmpty) {
      return const <Station>[];
    }
    final ResultSet rows = _db.select(
      '''
      SELECT station_code, station_name, latitude, longitude
      FROM stations
      WHERE station_code LIKE ?1 OR station_name LIKE ?2
      ORDER BY (station_code = ?3) DESC, station_name
      LIMIT ?4
      ''',
      <Object?>['$q%', '%$q%', q, limit],
    );

    final DataMeta meta = dataMeta;
    return rows
        .map((Row row) {
          return Station(
            code: row['station_code'] as String,
            name: row['station_name'] as String,
            latitude: (row['latitude'] as num?)?.toDouble(),
            longitude: (row['longitude'] as num?)?.toDouble(),
            meta: meta,
          );
        })
        .toList(growable: false);
  }

  void dispose() => _db.dispose();
}
