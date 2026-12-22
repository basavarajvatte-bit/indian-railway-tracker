import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/open.dart';
import 'package:railpath/core/db/railpack.dart';
import 'package:railpath/services/pack_manager.dart';

void main() {
  late Directory temp;

  setUpAll(() {
    // On Android the plugin ships SQLite; on a Linux test host it is
    // libsqlite3.so.0, which the package does not look for by default.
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
  });

  setUp(() {
    temp = Directory.systemTemp.createTempSync('railpath_pack_test');
  });

  tearDown(() {
    if (temp.existsSync()) {
      temp.deleteSync(recursive: true);
    }
  });

  test('a gzipped pack is unpacked into a readable database', () async {
    final List<int> raw = File('test/fixtures/railpack.sqlite')
        .readAsBytesSync();
    final Uint8List gz = Uint8List.fromList(gzip.encode(raw));
    final File target = File('${temp.path}/railpack.sqlite');

    await PackManager.writeGzipToFile(gz, target);

    expect(target.existsSync(), isTrue);
    final RailPack pack = RailPack.open(target);
    expect(pack.meta.snapshotDate, '2017-11-01');
    expect(pack.searchTrains('12951'), isNotEmpty);
    pack.dispose();
  });

  test('something that is not SQLite is refused, not written', () async {
    final Uint8List gz = Uint8List.fromList(
      gzip.encode(List<int>.filled(4096, 65)),
    );
    final File target = File('${temp.path}/railpack.sqlite');

    expect(
      () => PackManager.writeGzipToFile(gz, target),
      throwsA(isA<PackException>()),
    );
    expect(target.existsSync(), isFalse);
  });
}
