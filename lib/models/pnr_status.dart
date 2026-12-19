import 'data_meta.dart';

class PnrPassenger {
  const PnrPassenger({
    required this.index,
    required this.bookingStatus,
    required this.currentStatus,
    this.coach,
    this.berth,
  });

  final int index;
  final String bookingStatus;
  final String currentStatus;
  final String? coach;
  final String? berth;

  factory PnrPassenger.fromJson(Map<String, dynamic> json) => PnrPassenger(
        index: (json['index'] as num?)?.toInt() ?? 0,
        bookingStatus: json['bookingStatus'] as String? ?? '',
        currentStatus: json['currentStatus'] as String? ?? '',
        coach: json['coach'] as String?,
        berth: json['berth'] as String?,
      );

  /// "CNF · B4 · 58 LB", skipping the parts the source did not give.
  String get summary => <String>[
        if (currentStatus.isNotEmpty) currentStatus,
        if (coach != null && coach!.isNotEmpty) coach!,
        if (berth != null && berth!.isNotEmpty) berth!,
      ].join(' · ');
}

/// PNR result. Deliberately holds no name, age or gender, and is never cached,
/// logged or written to disk.
class PnrStatus {
  const PnrStatus({
    required this.pnr,
    required this.trainNumber,
    required this.meta,
    required this.passengers,
    this.trainName,
    this.chartPrepared = false,
    this.chartStatus,
  });

  final String pnr;
  final String trainNumber;
  final String? trainName;
  final bool chartPrepared;
  final String? chartStatus;
  final List<PnrPassenger> passengers;
  final DataMeta meta;

  /// Redacted form, safe for a log line or a crash report.
  String get redactedPnr => '${pnr.length >= 2 ? pnr.substring(0, 2) : ''}****';

  factory PnrStatus.fromJson(Map<String, dynamic> json) {
    final List<dynamic> raw = json['passengers'] is List<dynamic>
        ? json['passengers'] as List<dynamic>
        : <dynamic>[];
    return PnrStatus(
      pnr: json['pnr'] as String? ?? '',
      trainNumber: json['trainNumber'] as String? ?? '',
      trainName: json['trainName'] as String?,
      chartPrepared: json['chartPrepared'] as bool? ?? false,
      chartStatus: json['chartStatus'] as String?,
      passengers: raw
          .whereType<Map<String, dynamic>>()
          .map(PnrPassenger.fromJson)
          .toList(growable: false),
      meta: DataMeta.fromJson(
        json['meta'] is Map<String, dynamic>
            ? json['meta'] as Map<String, dynamic>
            : <String, dynamic>{},
      ),
    );
  }

  @override
  String toString() => 'PnrStatus($redactedPnr, $trainNumber)';
}
