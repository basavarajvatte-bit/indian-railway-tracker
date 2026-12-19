import 'dart:ffi';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/open.dart';
import 'package:railpath/core/db/railpack.dart';
import 'package:railpath/models/data_meta.dart';
import 'package:railpath/models/stop.dart';
import 'package:railpath/models/station.dart';
import 'package:railpath/models/train.dart';
import 'package:railpath/models/trains_between.dart';

void main() {
  RailPack? pack;

  setUpAll(() {
    // On Android the sqlite3_flutter_libs plugin ships the library. On a Linux
    // test host it is present as libsqlite3.so.0, which the package does not
    // look for by default, so point it at the real file.
    if (Platform.isLinux || Platform.isMacOS) {
      open.overrideFor(OperatingSystem.linux, () {
        for (final String candidate in <String>[
          'libsqlite3.so.0',
          'libsqlite3.so',
          'libsqlite3.dylib',
        ]) {
          try {
            return DynamicLibrary.open(candidate);
          } on ArgumentError {
            continue;
          }
        }
        throw StateError('No SQLite library found for the test host');
      });
    }
    pack = RailPack.open(File('test/fixtures/railpack.sqlite'));
  });

  tearDownAll(() => pack?.dispose());

  test('reads the pack meta, including the snapshot date', () {
    expect(pack!.meta.snapshotDate, '2017-11-01');
    expect(pack!.meta.trains, 3);
    expect(pack!.meta.stops, 12);
    expect(pack!.meta.stations, 10);
    expect(pack!.meta.licence, contains('OGD'));
  });

  test('every train carries the pack as its source, marked scheduled', () {
    final List<Train> trains = pack!.searchTrains('12951');
    expect(trains, isNotEmpty);
    expect(trains.first.meta.kind, DataKind.scheduled);
    expect(trains.first.meta.source, contains('2017-11-01'));
    expect(trains.first.meta.effectiveKind(), DataKind.scheduled);
  });

  test('finds a train by number', () {
    final List<Train> trains = pack!.searchTrains('12951');
    expect(trains, hasLength(1));
    expect(trains.first.name, 'Mumbai Rajdhani Express');
    expect(trains.first.fromCode, 'MMCT');
    expect(trains.first.toCode, 'NDLS');
    expect(trains.first.departure, '17:00');
    expect(trains.first.arrival, '08:32');
  });

  test('finds trains by name, case-insensitively', () {
    final List<Train> trains = pack!.searchTrains('shatabdi');
    expect(trains, hasLength(1));
    expect(trains.first.number, '12009');
  });

  test('an empty query returns nothing rather than everything', () {
    expect(pack!.searchTrains(''), isEmpty);
    expect(pack!.searchTrains('   '), isEmpty);
  });

  test('a query that matches nothing returns nothing', () {
    expect(pack!.searchTrains('99999'), isEmpty);
  });

  test('returns the full route in order, with blank times left blank', () {
    final List<Stop> stops = pack!.stopsFor('12951');
    expect(stops, hasLength(5));
    expect(stops.first.stationCode, 'MMCT');
    expect(
      stops.first.arrival,
      isNull,
      reason: 'the origin has no arrival time',
    );
    expect(stops.first.departure, '17:00');
    expect(stops.last.stationCode, 'NDLS');
    expect(stops.last.arrival, '08:32');
    expect(
      stops.last.departure,
      isNull,
      reason: 'the terminus has no departure',
    );
    expect(stops.map((Stop s) => s.sequence).toList(), <int>[1, 2, 3, 4, 5]);
    expect(stops[2].stationCode, 'ST');
    expect(stops[2].distanceKm, 263);
  });

  test('finds trains that stop at both stations, in departure order', () {
    final List<TrainsBetweenResult> rows = pack!.trainsBetween('MMCT', 'NDLS');
    expect(rows, isNotEmpty);
    expect(rows.first.train.number, '12951');
    expect(rows.first.fromDeparture, '17:00');
    expect(rows.first.toArrival, '08:32');
  });

  test('does not offer a train running the other way', () {
    expect(pack!.trainsBetween('NDLS', 'MMCT'), isEmpty);
  });

  test('a station paired with itself returns nothing', () {
    expect(pack!.trainsBetween('MMCT', 'MMCT'), isEmpty);
  });

  test('an unknown station returns nothing, not a crash', () {
    expect(pack!.trainsBetween('MMCT', 'ZZZZ'), isEmpty);
  });

  test('stops for an unknown train is an empty list, not a crash', () {
    expect(pack!.stopsFor('00000'), isEmpty);
  });

  test('station search works by code and by name', () {
    final List<Station> byCode = pack!.searchStations('NDLS');
    expect(byCode, hasLength(1));
    expect(byCode.first.name, 'New Delhi');
    expect(byCode.first.latitude, closeTo(28.643, 0.01));

    final List<Station> byName = pack!.searchStations('surat');
    expect(byName, hasLength(1));
    expect(byName.first.code, 'ST');
  });

  test('opening a file that is not a pack fails with a clear message', () {
    expect(
      () => RailPack.open(File('test/fixtures/timetable.csv')),
      throwsA(isA<PackException>()),
    );
  });

  test('opening a missing file fails with a clear message', () {
    expect(
      () => RailPack.open(File('test/fixtures/nothing-here.sqlite')),
      throwsA(isA<PackException>()),
    );
  });
}
