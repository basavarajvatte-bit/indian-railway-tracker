import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/stations/station_directory.dart';

/// The station list, loaded once from the bundle and kept in memory.
///
/// No network call, no key: the file ships inside the app, so search works in
/// airplane mode and the first result is instant.
final FutureProvider<StationDirectory> stationDirectoryProvider =
    FutureProvider<StationDirectory>((Ref ref) async {
      final String raw = await rootBundle.loadString(
        'assets/data/stations.json',
      );
      return StationDirectory.fromJsonString(raw);
    });
