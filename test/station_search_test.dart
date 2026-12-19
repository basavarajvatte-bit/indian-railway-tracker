import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/core/stations/station_directory.dart';
import 'package:railpath/core/stations/station_entry.dart';

void main() {
  late StationDirectory directory;

  setUpAll(() {
    directory = StationDirectory.fromJsonString(
      File('assets/data/stations.json').readAsStringSync(),
    );
  });

  List<String> codes(List<StationEntry> rows) =>
      rows.map((StationEntry s) => s.code).toList();

  test('the bundled file has the whole network', () {
    expect(directory.count, greaterThan(8000));
    expect(directory.date, isNotEmpty);
  });

  test('a station code puts that station first', () {
    expect(directory.search('LKO').first.code, 'LKO');
    expect(directory.search('lko').first.code, 'LKO');
    expect(directory.search('ndls').first.code, 'NDLS');
    expect(directory.search('NDLS').first.code, 'NDLS');
  });

  test('a city shows all of its stations, the main one first', () {
    final List<StationEntry> lucknow = directory.search('lucknow');
    expect(codes(lucknow), contains('LKO'));
    expect(codes(lucknow), contains('LJN'));
    expect(lucknow.first.code, 'LKO');

    final List<StationEntry> delhi = directory.search('delhi');
    expect(codes(delhi), contains('NDLS'));
    expect(delhi.first.code, 'NDLS');
  });

  test('a misspelt city still finds it', () {
    expect(codes(directory.search('lakhnau')), contains('LKO'));
    expect(codes(directory.search('lakhnow')), contains('LKO'));
    expect(codes(directory.search('puna')), contains('PUNE'));
  });

  test('part of a name works', () {
    // The dataset names LKO simply "Lucknow" and LJN "Lucknow Jn", so a search
    // for "charbagh" finds nothing: that is the data, not the search.
    expect(codes(directory.search('alambagh')), contains('AMV'));
    expect(codes(directory.search('gomti')), contains('GTNR'));
    expect(codes(directory.search('shivaji')), contains('SVJR'));
  });

  test('old names find the station under its current name', () {
    expect(codes(directory.search('banaras')), contains('BSB'));
    expect(codes(directory.search('bombay')), isNotEmpty);
  });

  test('a city with one station still returns it', () {
    expect(codes(directory.search('pune')), contains('PUNE'));
  });

  test('rubbish returns nothing rather than a wrong guess', () {
    expect(directory.search('xyz123'), isEmpty);
  });

  test('an empty query returns nothing', () {
    expect(directory.search(''), isEmpty);
    expect(directory.search('   '), isEmpty);
  });

  test('no station appears twice', () {
    final List<String> result = codes(directory.search('delhi', limit: 50));
    expect(result.toSet().length, result.length);
  });

  test('every station of a city can be listed directly', () {
    final List<StationEntry> pune = directory.stationsInCity('Pune');
    expect(codes(pune), contains('PUNE'));
    expect(codes(pune), contains('SVJR'));
  });
}
