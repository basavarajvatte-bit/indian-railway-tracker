import '../models/data_meta.dart';
import '../models/pnr_status.dart';
import '../models/train.dart';
import '../models/train_status.dart';
import 'rail_data_provider.dart';

/// Development-only sample data, so the search and timetable screens can be
/// built and tested before the offline reference pack exists.
///
/// It carries [DataKind.scheduled] and a source string that says "sample", so
/// the UI labels it as sample data. It never invents a live position or a PNR
/// result: those capabilities are deliberately absent.
class SampleRailDataProvider extends RailDataProvider {
  SampleRailDataProvider({DateTime? now})
      : _meta = DataMeta(
          source: 'Sample data — development only',
          kind: DataKind.scheduled,
          fetchedAt: now ?? DateTime.now().toUtc(),
          confidence: Confidence.none,
        );

  final DataMeta _meta;

  static const List<Train> _sampleTrains = <Train>[];

  @override
  String get name => 'sample';

  @override
  Set<RailCapability> get capabilities => const <RailCapability>{
        RailCapability.trainSearch,
        RailCapability.timetable,
      };

  List<Train> get _trains => <Train>[
        Train(
          number: '12951',
          name: 'Mumbai Rajdhani Express',
          category: 'Rajdhani',
          fromCode: 'MMCT',
          toCode: 'NDLS',
          departure: '17:00',
          arrival: '08:32',
          runningDays: const <int>[1, 2, 3, 4, 5, 6, 7],
          meta: _meta,
        ),
        Train(
          number: '12009',
          name: 'Shatabdi Express',
          category: 'Shatabdi',
          fromCode: 'MMCT',
          toCode: 'ADI',
          departure: '06:25',
          arrival: '12:55',
          runningDays: const <int>[1, 2, 3, 4, 5, 6],
          meta: _meta,
        ),
        Train(
          number: '22221',
          name: 'Vande Bharat Express',
          category: 'Vande Bharat',
          fromCode: 'CSMT',
          toCode: 'NJP',
          departure: '05:50',
          arrival: '21:20',
          runningDays: const <int>[1, 2, 3, 4, 5, 6],
          meta: _meta,
        ),
      ];

  @override
  Future<List<Train>> searchTrains(String query) async {
    final String q = query.trim().toLowerCase();
    if (q.isEmpty) {
      return const <Train>[];
    }
    return _trains
        .where(
          (Train t) =>
              t.number.contains(q) ||
              t.name.toLowerCase().contains(q) ||
              t.fromCode.toLowerCase() == q ||
              t.toCode.toLowerCase() == q,
        )
        .toList(growable: false);
  }

  @override
  Future<TrainStatus> statusFor(String trainNumber) async =>
      throw const CapabilityNotSupported(RailCapability.liveStatus);

  @override
  Future<PnrStatus> pnrFor(String pnr) async =>
      throw const CapabilityNotSupported(RailCapability.pnr);
}
