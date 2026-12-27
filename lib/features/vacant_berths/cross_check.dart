import 'berth_parser.dart';
import 'chart_coaches.dart';
import 'chart_runner.dart';
import 'group_planner.dart';
import 'seat_plan_text.dart';

/// What the second look found.
class CrossCheckResult {
  const CrossCheckResult({
    required this.errors,
    required this.warnings,
    required this.notes,
    required this.berthsChecked,
  });

  /// The app shows something the chart data does not support.
  final List<String> errors;

  /// Nothing is proven wrong, but the result may be incomplete.
  final List<String> warnings;

  /// For comparing by hand. Never changes the verdict.
  final List<String> notes;
  final int berthsChecked;

  bool get isWrong => errors.isNotEmpty;
  bool get isUnsure => errors.isEmpty && warnings.isNotEmpty;

  String get text {
    final StringBuffer out = StringBuffer(
      isWrong
          ? '❌ Galat data mila'
          : isUnsure
              ? '⚠️ Poora pakka nahi hai'
              : '✅ App ka hisaab chart ke data se match karta hai',
    );
    out.write('\n$berthsChecked berth dobara check hui.');
    void section(String title, List<String> lines) {
      if (lines.isEmpty) {
        return;
      }
      out.write('\n\n$title');
      for (final String line in lines.take(15)) {
        out.write('\n• $line');
      }
      if (lines.length > 15) {
        out.write('\n• aur ${lines.length - 15}');
      }
    }

    section('Galtiyan:', errors);
    section('Dhyan dein:', warnings);
    section('Khud milayein:', notes);
    out.write(
      '\n\nYe check usi data par hai jo IRCTC se aaya tha. IRCTC ke page se '
      'bhi 2-3 berth khud milayein.',
    );
    return out.toString();
  }
}

/// Recounts the free berths from the raw chart answers, without using the code
/// that built the screen, and compares the two.
CrossCheckResult crossCheck({
  required List<ChartAnswer> answers,
  required List<String> route,
  required String fromCode,
  required String toCode,
  required List<ChartCoach> coaches,
  required List<CoachVacancies> shown,
  required List<String> missingCoaches,
  required GroupPlan? plan,
}) {
  final List<String> errors = <String>[];
  final List<String> warnings = <String>[];
  final List<String> notes = <String>[];

  final int from = route.indexOf(fromCode);
  final int to = route.indexOf(toCode);
  if (from < 0 || to <= from) {
    return const CrossCheckResult(
      errors: <String>['From/To station is train ke raste se match nahi karte'],
      warnings: <String>[],
      notes: <String>[],
      berthsChecked: 0,
    );
  }

  // The latest answer for each coach.
  final Map<String, List<dynamic>> raw = <String, List<dynamic>>{};
  for (final ChartAnswer answer in answers) {
    if (!answer.isOk) {
      continue;
    }
    final Object? json = answer.json;
    if (json is! Map<String, dynamic>) {
      continue;
    }
    final Object? bdd = json['bdd'];
    final String name = json['coachName']?.toString() ?? '';
    if (bdd is List<dynamic> && bdd.isNotEmpty) {
      raw[name] = bdd;
    }
  }

  final Set<String> known = coaches.map((ChartCoach c) => c.name).toSet();

  // What the chart data says: "coach/berth" to its free stretches.
  final Map<String, String> expected = <String, String>{};
  // "coach/berth" to the legs (by station index) that are free.
  final Map<String, Set<int>> freeLegs = <String, Set<int>>{};
  int checked = 0;

  for (final MapEntry<String, List<dynamic>> coach in raw.entries) {
    if (!known.contains(coach.key)) {
      errors.add('Dabba ${coach.key} is train ki coach list me nahi hai');
    }
    final Set<String> numbers = <String>{};
    int offRoute = 0;
    int unknown = 0;
    for (final Object? item in coach.value) {
      if (item is! Map<String, dynamic> || item['berthNo'] is! num) {
        continue;
      }
      checked++;
      final int number = (item['berthNo'] as num).toInt();
      final String id = '${coach.key}/$number';
      if (!numbers.add(id)) {
        errors.add('$id chart data me do baar aayi hai');
      }
      final Object? bsd = item['bsd'];
      if (item['enable'] != true || bsd is! List<dynamic>) {
        continue;
      }
      final List<List<Object?>> splits = <List<Object?>>[];
      for (final Object? split in bsd) {
        if (split is! Map<String, dynamic>) {
          continue;
        }
        final int a =
            route.indexOf((split['from'] ?? '').toString().toUpperCase());
        final int b =
            route.indexOf((split['to'] ?? '').toString().toUpperCase());
        if (a < 0 || b < 0) {
          offRoute++;
          continue;
        }
        if (split['occupancy'] is! bool) {
          unknown++;
        }
        splits.add(<Object?>[a, b, split['occupancy']]);
      }

      final Set<int> free = <int>{};
      bool clash = false;
      for (int leg = from; leg < to; leg++) {
        final Iterable<List<Object?>> covering = splits.where(
          (List<Object?> s) => (s[0]! as int) <= leg && (s[1]! as int) > leg,
        );
        final bool saysFree = covering.any((List<Object?> s) => s[2] == false);
        final bool saysTaken = covering.any((List<Object?> s) => s[2] != false);
        if (saysFree && !saysTaken) {
          free.add(leg);
        }
        clash = clash || (saysFree && saysTaken);
      }
      if (clash) {
        warnings.add(
          '$id: chart me ek hi raste par khali aur bhari dono likha hai',
        );
      }
      if (free.isEmpty) {
        continue;
      }
      freeLegs[id] = free;
      expected[id] = _stretches(free, route);
    }
    if (offRoute > 0) {
      warnings.add(
        'Dabba ${coach.key}: $offRoute entry ke station app ke route me nahi '
        'hain, kuch khali seat chhoot sakti hai',
      );
    }
    if (unknown > 0) {
      warnings.add(
        'Dabba ${coach.key}: $unknown entry me khali/bhari nahi likha',
      );
    }
  }

  // What the screen shows.
  final Map<String, String> actual = <String, String>{};
  final Set<String> seenCoaches = <String>{};
  for (final CoachVacancies coach in shown) {
    if (!seenCoaches.add(coach.coachName)) {
      errors.add('Dabba ${coach.coachName} screen par do baar dikh raha hai');
    }
    if (!raw.containsKey(coach.coachName)) {
      errors.add('Dabba ${coach.coachName} ka chart data maujood hi nahi hai');
    }
    for (final BerthRow row in coach.rows) {
      actual['${coach.coachName}/${row.berth.berthNo}'] = row.segments
          .map((VacantSegment s) => '${s.from}-${s.to}')
          .join(', ');
    }
  }

  actual.forEach((String id, String value) {
    final String? right = expected[id];
    if (right == null) {
      errors.add('$id khali dikhayi hai ($value), chart me khali nahi hai');
    } else if (right != value) {
      errors.add('$id: app me $value, chart me $right');
    }
  });
  expected.forEach((String id, String value) {
    if (!actual.containsKey(id)) {
      errors.add('$id khali hai ($value) par app me nahi dikhi');
    }
  });

  // The plan is what a passenger acts on, so every step is checked again.
  final Set<String> taken = <String>{};
  for (final PassengerPlan passenger
      in plan?.passengers ?? const <PassengerPlan>[]) {
    for (final PlanStep step in passenger.steps) {
      if (!step.isSitting) {
        continue;
      }
      final String id = '${step.coachName}/${step.berthNo}';
      final int a = route.indexOf(step.from);
      final int b = route.indexOf(step.to);
      for (int leg = a; a >= 0 && leg < b; leg++) {
        if (!(freeLegs[id]?.contains(leg) ?? false)) {
          errors.add(
            'Plan: $id ${route[leg]}-${route[leg + 1]} par khali nahi hai',
          );
        } else if (!taken.add('$id@$leg')) {
          errors.add('Plan: $id ek saath do logon ko di gayi hai');
        }
      }
    }
  }

  if (raw.isEmpty) {
    warnings.add('Kisi bhi dabbe ka berth data nahi mila');
  }
  if (missingCoaches.isNotEmpty) {
    warnings.add('Ye dabbe padhe nahi gaye: ${missingCoaches.join(', ')}');
  }
  for (final ChartCoach coach in coaches) {
    if (coach.vacantBerths != null && raw.containsKey(coach.name)) {
      final int mine = freeLegs.keys
          .where((String id) => id.startsWith('${coach.name}/'))
          .length;
      if (mine != coach.vacantBerths) {
        notes.add(
          'Dabba ${coach.name}: IRCTC ki ginti ${coach.vacantBerths}, app ki '
          'ginti $mine (ginne ka tareeka alag ho sakta hai)',
        );
      }
    }
  }

  return CrossCheckResult(
    errors: errors,
    warnings: warnings,
    notes: notes,
    berthsChecked: checked,
  );
}

/// Neighbouring free legs joined: "LTT-TNA, KYJ-TVC".
String _stretches(Set<int> legs, List<String> route) {
  final List<int> sorted = legs.toList()..sort();
  final List<String> out = <String>[];
  int start = sorted.first;
  for (int i = 0; i < sorted.length; i++) {
    if (i == sorted.length - 1 || sorted[i + 1] != sorted[i] + 1) {
      out.add('${route[start]}-${route[sorted[i] + 1]}');
      if (i < sorted.length - 1) {
        start = sorted[i + 1];
      }
    }
  }
  return out.join(', ');
}
