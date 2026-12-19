import '../core/config/app_config.dart';
import '../core/db/railpack.dart';
import '../core/errors/app_failure.dart';
import '../models/station.dart';
import '../models/stop.dart';
import '../models/train.dart';
import '../models/trains_between.dart';
import '../services/pack_manager.dart';

/// Train search and timetables, read from the offline pack.
///
/// Nothing here touches the network: the pack is a file on the device, so search
/// and timetables work in airplane mode. Downloading a pack is the only online
/// action, and it is explicit.
class TrainRepository {
  TrainRepository(this._packs);

  final PackManager _packs;

  RailPack? _pack;
  bool _tried = false;

  Future<RailPack?> pack() async {
    if (!_tried) {
      _pack = await _packs.load();
      _tried = true;
    }
    return _pack;
  }

  bool get canDownload => AppConfig.railPackUrl.isNotEmpty;

  Future<RailPackMeta?> meta() async => (await pack())?.meta;

  Future<List<Train>> search(String query) async {
    final RailPack? pack = await this.pack();
    if (pack == null) {
      throw const DataUnavailableFailure(
        'The offline timetable has not been downloaded on this phone yet.',
      );
    }
    return pack.searchTrains(query);
  }

  Future<List<Station>> searchStations(String query) async {
    final RailPack? pack = await this.pack();
    if (pack == null) {
      throw const DataUnavailableFailure(
        'The offline timetable has not been downloaded on this phone yet.',
      );
    }
    return pack.searchStations(query);
  }

  Future<List<TrainsBetweenResult>> trainsBetween(
    String fromCode,
    String toCode,
  ) async {
    final RailPack? pack = await this.pack();
    if (pack == null) {
      throw const DataUnavailableFailure(
        'The offline timetable has not been downloaded on this phone yet.',
      );
    }
    return pack.trainsBetween(fromCode, toCode);
  }

  Future<List<Stop>> stops(String trainNumber) async {
    final RailPack? pack = await this.pack();
    if (pack == null) {
      throw const DataUnavailableFailure(
        'The offline timetable has not been downloaded on this phone yet.',
      );
    }
    return pack.stopsFor(trainNumber);
  }

  /// Downloads the pack and makes it the one search reads from.
  Future<RailPackMeta> downloadPack({
    void Function(int received, int? total)? onProgress,
  }) async {
    if (!canDownload) {
      throw const DataUnavailableFailure(
        'No timetable pack source is configured for this build.',
      );
    }
    final RailPack pack = await _packs.download(
      AppConfig.railPackUrl,
      onProgress: onProgress,
    );
    _pack = pack;
    _tried = true;
    return pack.meta;
  }
}
