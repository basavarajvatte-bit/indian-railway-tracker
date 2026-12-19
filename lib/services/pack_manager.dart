import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../core/db/railpack.dart';

/// Owns the offline timetable file on the device: where it lives, whether it is
/// usable, and how a new one arrives.
class PackManager {
  PackManager({http.Client? client, Future<Directory> Function()? directory})
      : _client = client ?? http.Client(),
        _directory = directory ?? getApplicationSupportDirectory;

  final http.Client _client;
  final Future<Directory> Function() _directory;

  static const String _fileName = 'railpack.sqlite';
  static const List<int> _sqliteHeader = <int>[
    0x53,
    0x51,
    0x4c,
    0x69,
    0x74,
    0x65,
    0x20,
    0x66,
    0x6f,
    0x72,
    0x6d,
    0x61,
    0x74,
    0x20,
    0x33,
  ];

  Future<File> packFile() async {
    final Directory dir = await _directory();
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
    return File('${dir.path}/$_fileName');
  }

  /// Name of the timetable that ships inside the app, gzipped.
  static const String bundledAsset = 'assets/data/railpack.sqlite.gz';

  /// The open pack. On a fresh install the bundled timetable is unpacked first,
  /// so search works straight away with no download.
  Future<RailPack?> load() async {
    final File file = await packFile();
    if (!file.existsSync()) {
      final bool installed = await installBundled();
      if (!installed) {
        return null;
      }
    }
    return RailPack.open(file);
  }

  /// Unpacks the timetable that ships inside the app. Returns false when the
  /// build has no bundled pack.
  Future<bool> installBundled() async {
    try {
      final ByteData data = await rootBundle.load(bundledAsset);
      final File target = await packFile();
      await writeGzipToFile(data.buffer.asUint8List(), target);
      return true;
    } on Exception {
      return false;
    }
  }

  /// Decompress [gzipped] into [target], via a temporary file so a half-written
  /// pack can never replace a working one.
  static Future<void> writeGzipToFile(Uint8List gzipped, File target) async {
    final File temp = File('${target.path}.part');
    final List<int> raw = gzip.decode(gzipped);
    if (raw.length < 1024 || !_looksLikeSqlite(raw)) {
      if (temp.existsSync()) {
        await temp.delete();
      }
      throw const PackException(
        'The bundled timetable is not a SQLite database.',
      );
    }
    await temp.writeAsBytes(raw, flush: true);
    if (target.existsSync()) {
      await target.delete();
    }
    await temp.rename(target.path);
  }

  static bool _looksLikeSqlite(List<int> bytes) {
    for (int i = 0; i < _sqliteHeader.length; i++) {
      if (bytes[i] != _sqliteHeader[i]) {
        return false;
      }
    }
    return true;
  }

  /// Download a pack and swap it in only if the file really is SQLite.
  ///
  /// A half-written download must never replace a working pack, so the bytes go
  /// to a temporary file first and are moved into place at the end.
  Future<RailPack> download(
    String url, {
    void Function(int received, int? total)? onProgress,
  }) async {
    if (url.isEmpty) {
      throw const PackException('No timetable pack source is configured.');
    }
    final File target = await packFile();
    final File temp = File('${target.path}.part');

    final http.StreamedResponse response = await _client.send(
      http.Request('GET', Uri.parse(url)),
    );
    if (response.statusCode != 200) {
      throw PackException('The pack server answered ${response.statusCode}');
    }

    final int? total = response.contentLength;
    final IOSink sink = temp.openWrite();
    int received = 0;
    try {
      await for (final List<int> chunk in response.stream) {
        sink.add(chunk);
        received += chunk.length;
        onProgress?.call(received, total);
      }
    } finally {
      await sink.flush();
      await sink.close();
    }

    if (received < 1024) {
      await temp.delete();
      throw const PackException('The downloaded pack was empty or too small.');
    }

    final List<int> head = await temp.openRead(0, _sqliteHeader.length).first;
    bool isSqlite = head.length == _sqliteHeader.length;
    for (int i = 0; isSqlite && i < _sqliteHeader.length; i++) {
      isSqlite = head[i] == _sqliteHeader[i];
    }
    if (!isSqlite) {
      await temp.delete();
      throw const PackException(
        'The downloaded file is not a SQLite database.',
      );
    }

    if (target.existsSync()) {
      await target.delete();
    }
    await temp.rename(target.path);
    return RailPack.open(target);
  }

  void close() => _client.close();
}
