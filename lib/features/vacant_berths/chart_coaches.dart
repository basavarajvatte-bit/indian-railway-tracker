/// One coach from the verified `cdd` list of a trainComposition response.
///
/// Verified field names only: `coachName`, `classCode`, `positionFromEngine`,
/// `vacantBerths`. Nothing else is assumed.
class ChartCoach {
  const ChartCoach({
    required this.name,
    this.classCode,
    this.positionFromEngine,
    this.vacantBerths,
  });

  final String name;
  final String? classCode;
  final int? positionFromEngine;
  final int? vacantBerths;

  /// The class this coach belongs to, when the response says so.
  String get cls => classCode ?? '';
}

class ChartCoaches {
  const ChartCoaches._();

  /// Reads `cdd` out of a trainComposition payload. Empty when it is missing.
  static List<ChartCoach> parse(Object? payload) {
    final Object? root = _unwrap(payload);
    if (root is! Map<String, dynamic>) {
      return const <ChartCoach>[];
    }
    final Object? cdd = root['cdd'];
    if (cdd is! List<dynamic>) {
      return const <ChartCoach>[];
    }

    final List<ChartCoach> coaches = <ChartCoach>[];
    for (final Object? item in cdd) {
      if (item is! Map<String, dynamic>) {
        continue;
      }
      final Object? name = item['coachName'];
      if (name == null || name.toString().trim().isEmpty) {
        continue;
      }
      coaches.add(
        ChartCoach(
          name: name.toString(),
          classCode: item['classCode']?.toString(),
          positionFromEngine: _int(item['positionFromEngine']),
          vacantBerths: _int(item['vacantBerths']),
        ),
      );
    }
    coaches.sort((ChartCoach a, ChartCoach b) {
      final int pa = a.positionFromEngine ?? 999;
      final int pb = b.positionFromEngine ?? 999;
      return pa.compareTo(pb);
    });
    return coaches;
  }

  static Object? _unwrap(Object? payload) {
    if (payload is Map<String, dynamic>) {
      final Object? data = payload['data'];
      if (data is Map<String, dynamic> && data['cdd'] != null) {
        return data;
      }
    }
    return payload;
  }

  static int? _int(Object? value) {
    if (value is num) {
      return value.toInt();
    }
    if (value is String) {
      return int.tryParse(value.replaceAll(RegExp(r'[^0-9-]'), ''));
    }
    return null;
  }
}

/// Coaches worth reading: sleeper is skipped unless the switch is on.
/// The class field decides, never the coach name.
List<ChartCoach> readableCoaches(
  List<ChartCoach> coaches, {
  required bool seeSleeper,
  bool seeFirstAc = false,
}) =>
    coaches.where((ChartCoach c) {
      final String cls = c.cls.toUpperCase();
      if (!seeSleeper && cls == 'SL') {
        return false;
      }
      // First AC is decided by the class code, never by the coach name.
      if (!seeFirstAc && cls == '1A') {
        return false;
      }
      return true;
    }).toList(growable: false);

/// The coaches skipped because they are First AC.
List<String> skippedFirstAc(
  List<ChartCoach> coaches, {
  required bool seeFirstAc,
}) =>
    seeFirstAc
        ? const <String>[]
        : coaches
            .where((ChartCoach c) => c.cls.toUpperCase() == '1A')
            .map((ChartCoach c) => c.name)
            .toList(growable: false);

/// The coaches that were deliberately not read.
List<String> skippedCoaches(
  List<ChartCoach> coaches, {
  required bool seeSleeper,
}) =>
    seeSleeper
        ? const <String>[]
        : coaches
            .where((ChartCoach c) => c.cls.toUpperCase() == 'SL')
            .map((ChartCoach c) => c.name)
            .toList(growable: false);
