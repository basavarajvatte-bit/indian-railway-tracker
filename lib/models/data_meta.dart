import '../core/config/app_config.dart';

/// What kind of information a value is.
enum DataKind {
  /// Reported by the operator and fresh.
  live,

  /// Reported by the operator, but older than the freshness window.
  lastReported,

  /// From the timetable. Not a report of where the train is.
  scheduled,

  /// Computed by us. Must name the method used.
  estimated,

  /// We do not have this information from any authorised source.
  unavailable,
}

enum Confidence { high, medium, low, none }

/// Provenance for every railway value the app displays.
///
/// This object is required by every data model, so no screen can show a train
/// position, a time or a status without saying where it came from and how old
/// it is.
class DataMeta {
  DataMeta({
    required this.source,
    required this.kind,
    required this.fetchedAt,
    this.confidence = Confidence.none,
    this.cached = false,
    this.estimateMethod,
  })  : assert(
          source.trim().isNotEmpty,
          'DataMeta.source must name a real source',
        ),
        assert(
          kind != DataKind.estimated ||
              (estimateMethod != null && estimateMethod.trim().isNotEmpty),
          'estimated data must name the method used to estimate it',
        );

  final String source;
  final DataKind kind;
  final DateTime fetchedAt;
  final Confidence confidence;
  final bool cached;
  final String? estimateMethod;

  /// True when this value is older than the window that makes it useful.
  bool isStale({DateTime? now}) {
    final DateTime reference = now ?? DateTime.now();
    final Duration age = reference.difference(fetchedAt);
    return switch (kind) {
      DataKind.live => age > AppConfig.liveReportMaxAge,
      DataKind.scheduled => age > AppConfig.referenceDataMaxAge,
      DataKind.lastReported || DataKind.estimated => true,
      DataKind.unavailable => false,
    };
  }

  /// The kind to display, after downgrading anything that has aged out.
  DataKind effectiveKind({DateTime? now}) {
    if (kind == DataKind.live && isStale(now: now)) {
      return DataKind.lastReported;
    }
    return kind;
  }

  factory DataMeta.fromJson(Map<String, dynamic> json) => DataMeta(
        source: json['source'] as String? ?? '',
        kind: DataKind.values.firstWhere(
          (DataKind k) => k.name == json['kind'],
          orElse: () => DataKind.unavailable,
        ),
        fetchedAt:
            DateTime.tryParse(json['fetchedAt'] as String? ?? '')?.toUtc() ??
                DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
        confidence: Confidence.values.firstWhere(
          (Confidence c) => c.name == json['confidence'],
          orElse: () => Confidence.none,
        ),
        cached: json['cached'] as bool? ?? false,
        estimateMethod: json['estimateMethod'] as String?,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'source': source,
        'kind': kind.name,
        'fetchedAt': fetchedAt.toUtc().toIso8601String(),
        'confidence': confidence.name,
        'cached': cached,
        if (estimateMethod != null) 'estimateMethod': estimateMethod,
      };

  /// The provenance of "we do not have this".
  static DataMeta unavailable() => DataMeta(
        source: 'none',
        kind: DataKind.unavailable,
        fetchedAt: DateTime.now().toUtc(),
        confidence: Confidence.none,
      );

  @override
  String toString() => 'DataMeta($source, ${kind.name}, $fetchedAt)';
}
