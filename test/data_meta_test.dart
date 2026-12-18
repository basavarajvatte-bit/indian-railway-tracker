import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/models/data_meta.dart';
import 'package:railpath/models/train_status.dart';

void main() {
  group('DataMeta', () {
    test('refuses an empty source', () {
      expect(
        () => DataMeta(
          source: '   ',
          kind: DataKind.live,
          fetchedAt: DateTime.now(),
        ),
        throwsA(isA<AssertionError>()),
      );
    });

    test('refuses estimated data without a method', () {
      expect(
        () => DataMeta(
          source: 'derived',
          kind: DataKind.estimated,
          fetchedAt: DateTime.now(),
        ),
        throwsA(isA<AssertionError>()),
      );
    });

    test('accepts estimated data that names its method', () {
      final DataMeta meta = DataMeta(
        source: 'derived',
        kind: DataKind.estimated,
        fetchedAt: DateTime.now(),
        estimateMethod: 'linear interpolation between station reports',
      );
      expect(meta.estimateMethod, isNotEmpty);
    });

    test('downgrades an old live report to lastReported', () {
      final DataMeta meta = DataMeta(
        source: 'provider',
        kind: DataKind.live,
        fetchedAt: DateTime.now().toUtc().subtract(const Duration(minutes: 45)),
      );
      expect(meta.effectiveKind(), DataKind.lastReported);
      expect(meta.isStale(), isTrue);
    });

    test('keeps a fresh live report live', () {
      final DataMeta meta = DataMeta(
        source: 'provider',
        kind: DataKind.live,
        fetchedAt: DateTime.now().toUtc(),
      );
      expect(meta.effectiveKind(), DataKind.live);
    });

    test('survives a json round trip', () {
      final DataMeta meta = DataMeta(
        source: 'railcore',
        kind: DataKind.scheduled,
        fetchedAt: DateTime.utc(2026, 12, 19, 9, 41),
        confidence: Confidence.high,
        cached: true,
      );
      final DataMeta back = DataMeta.fromJson(meta.toJson());
      expect(back.source, meta.source);
      expect(back.kind, meta.kind);
      expect(back.fetchedAt, meta.fetchedAt);
      expect(back.confidence, meta.confidence);
      expect(back.cached, isTrue);
    });

    test('unavailable meta carries no confidence', () {
      final DataMeta meta = DataMeta.unavailable();
      expect(meta.kind, DataKind.unavailable);
      expect(meta.confidence, Confidence.none);
    });
  });

  group('TrainStatus', () {
    test('an unavailable status carries no station', () {
      final TrainStatus status = TrainStatus.unavailable('12951');
      expect(status.isAvailable, isFalse);
      expect(status.currentStationCode, isNull);
      expect(status.nextStationCode, isNull);
    });

    test('refuses an unavailable status that names a station', () {
      expect(
        () => TrainStatus(
          trainNumber: '12951',
          currentStationCode: 'NDLS',
          meta: DataMeta.unavailable(),
        ),
        throwsA(isA<AssertionError>()),
      );
    });

    test('refuses progress outside 0..1', () {
      expect(
        () => TrainStatus(
          trainNumber: '12951',
          progress: 1.4,
          meta: DataMeta(
            source: 'provider',
            kind: DataKind.live,
            fetchedAt: DateTime.now(),
          ),
        ),
        throwsA(isA<AssertionError>()),
      );
    });
  });
}
