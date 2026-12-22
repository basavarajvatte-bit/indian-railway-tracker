/// Berth-level parsing from the verified coachComposition shape.
///
/// Only these fields are read: berthNo, berthCode, from, to, enable,
/// cabinCoupeNameNo, and each bsd split's splitNo, from, to, quota, occupancy.
/// Everything else is dropped at parse time.
class BerthSplit {
  const BerthSplit({
    required this.splitNo,
    required this.from,
    required this.to,
    required this.quota,
    required this.occupancy,
  });

  final int splitNo;
  final String from;
  final String to;
  final String quota;

  /// null when the page did not say. Unknown is never treated as vacant.
  final bool? occupancy;

  bool get isVacant => occupancy == false;
}

class Berth {
  const Berth({
    required this.berthNo,
    required this.berthCode,
    required this.from,
    required this.to,
    required this.enabled,
    required this.cabin,
    required this.splits,
  });

  final int berthNo;
  final String berthCode;
  final String from;
  final String to;
  final bool enabled;
  final String? cabin;
  final List<BerthSplit> splits;

  /// "Lower (L)", "Side Lower (R)" and so on. An unknown code is shown as is.
  String get typeLabel => berthTypeLabel(berthCode);

  /// "Lower" without the code, for sentences that already carry the berth.
  String get typeName => berthTypeLabel(berthCode).split(' (').first;
}

class CoachBerths {
  const CoachBerths({
    required this.coachName,
    required this.classCode,
    required this.berths,
  });

  final String coachName;

  /// Taken from cdd.classCode, never guessed from the coach name.
  final String classCode;
  final List<Berth> berths;
}

/// L=Lower, M=Middle, U=Upper, R=Side Lower, P=Side Upper.
String berthTypeLabel(String code) {
  switch (code.trim().toUpperCase()) {
    case 'L':
      return 'Lower (L)';
    case 'M':
      return 'Middle (M)';
    case 'U':
      return 'Upper (U)';
    case 'R':
      return 'Side Lower (R)';
    case 'P':
      return 'Side Upper (P)';
    default:
      return code;
  }
}

/// One stretch of the user's journey where the berth is free.
class VacantSegment {
  const VacantSegment({
    required this.from,
    required this.to,
    required this.quota,
  });

  final String from;
  final String to;
  final String quota;
}

class BerthParser {
  const BerthParser._();

  static CoachBerths? parseCoach(
    Object? json, {
    required Set<String> halts,
    String classCode = '',
  }) {
    if (json is! Map<String, dynamic>) {
      return null;
    }
    final Object? bdd = json['bdd'];
    if (bdd is! List<dynamic>) {
      return null;
    }
    final List<Berth> berths = <Berth>[];
    for (final Object? item in bdd) {
      final Berth? berth = _parseBerth(item, halts);
      if (berth != null) {
        berths.add(berth);
      }
    }
    return CoachBerths(
      coachName: json['coachName']?.toString() ?? '',
      classCode: classCode,
      berths: berths,
    );
  }

  static Berth? _parseBerth(Object? item, Set<String> halts) {
    if (item is! Map<String, dynamic>) {
      return null;
    }
    final Object? number = item['berthNo'];
    if (number is! num) {
      return null;
    }
    final List<BerthSplit> splits = <BerthSplit>[];
    final Object? bsd = item['bsd'];
    if (bsd is List<dynamic>) {
      for (final Object? split in bsd) {
        if (split is! Map<String, dynamic>) {
          continue;
        }
        final String from = (split['from'] ?? '').toString().toUpperCase();
        final String to = (split['to'] ?? '').toString().toUpperCase();
        // A stretch that is not on this train's halt list is not used.
        if (halts.isNotEmpty &&
            (!halts.contains(from) || !halts.contains(to))) {
          continue;
        }
        splits.add(
          BerthSplit(
            splitNo: (split['splitNo'] as num?)?.toInt() ?? 0,
            from: from,
            to: to,
            quota: (split['quota'] ?? '').toString(),
            occupancy: split['occupancy'] is bool
                ? split['occupancy'] as bool
                : null,
          ),
        );
      }
    }
    splits.sort((BerthSplit a, BerthSplit b) => a.splitNo.compareTo(b.splitNo));

    return Berth(
      berthNo: number.toInt(),
      berthCode: (item['berthCode'] ?? '').toString().toUpperCase(),
      from: (item['from'] ?? '').toString().toUpperCase(),
      to: (item['to'] ?? '').toString().toUpperCase(),
      enabled: item['enable'] == true,
      cabin: item['cabinCoupeNameNo']?.toString(),
      splits: splits,
    );
  }

  /// The vacant stretches inside [fromCode]..[toCode], adjacent ones merged.
  ///
  /// A berth whose enable flag is not true, or whose occupancy is unknown, is
  /// never reported as vacant.
  static List<VacantSegment> vacantWithin(
    Berth berth, {
    required List<String> route,
    required String fromCode,
    required String toCode,
  }) {
    if (!berth.enabled || berth.splits.isEmpty) {
      return const <VacantSegment>[];
    }
    final int from = route.indexOf(fromCode);
    final int to = route.indexOf(toCode);
    if (from < 0 || to < 0 || to <= from) {
      return const <VacantSegment>[];
    }

    final List<VacantSegment> out = <VacantSegment>[];
    VacantSegment? current;
    for (int i = from; i < to; i++) {
      final String legFrom = route[i];
      final String legTo = route[i + 1];
      final BerthSplit? split = _splitFor(berth.splits, route, legFrom, legTo);
      final bool vacant = split != null && split.isVacant;
      if (vacant) {
        if (current == null) {
          current = VacantSegment(from: legFrom, to: legTo, quota: split.quota);
        } else {
          current = VacantSegment(
            from: current.from,
            to: legTo,
            quota: current.quota,
          );
        }
      } else if (current != null) {
        out.add(current);
        current = null;
      }
    }
    if (current != null) {
      out.add(current);
    }
    return out;
  }

  static BerthSplit? _splitFor(
    List<BerthSplit> splits,
    List<String> route,
    String from,
    String to,
  ) {
    final int legFrom = route.indexOf(from);
    final int legTo = route.indexOf(to);
    if (legFrom < 0 || legTo < 0) {
      return null;
    }
    for (final BerthSplit split in splits) {
      final int sFrom = route.indexOf(split.from);
      final int sTo = route.indexOf(split.to);
      if (sFrom < 0 || sTo < 0) {
        continue;
      }
      if (sFrom <= legFrom && sTo >= legTo) {
        return split;
      }
    }
    return null;
  }
}

/// One berth with the stretches where it is free inside the user's journey.
class BerthRow {
  const BerthRow({
    required this.coachName,
    required this.berth,
    required this.segments,
  });

  final String coachName;
  final Berth berth;
  final List<VacantSegment> segments;

  bool get coversWholeJourney => segments.length == 1;
}

/// All the free berths of one coach, best first.
class CoachVacancies {
  const CoachVacancies({required this.coachName, required this.rows});

  final String coachName;
  final List<BerthRow> rows;

  int get freeCount => rows.length;
}

/// "Berth 45 - Lower (L): Surat (ST) se Vadodara (BRC) tak khali (quota GN)"
String berthLine(BerthRow row, String Function(String code) label) {
  final String stretches = row.segments
      .map(
        (VacantSegment s) =>
            '${label(s.from)} se ${label(s.to)} tak khali (quota ${s.quota})',
      )
      .join('; ');
  return 'Berth ${row.berth.berthNo} - ${row.berth.typeLabel}: $stretches';
}
