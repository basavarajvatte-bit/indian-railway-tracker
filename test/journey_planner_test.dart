import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/features/vacant_berths/journey_planner.dart';
import 'package:railpath/features/vacant_berths/models.dart';

/// Jammu Tawi -> ... -> Bhopal -> ... -> Kanyakumari, times made up for the test.
List<StopTime> jammuToKanyakumari() => const <StopTime>[
      StopTime(code: 'JAT', day: 1, departure: '09:00', km: 0),
      StopTime(
          code: 'LDH', day: 1, arrival: '13:00', departure: '13:10', km: 240),
      StopTime(
          code: 'UMB', day: 1, arrival: '15:00', departure: '15:10', km: 380),
      StopTime(
          code: 'NDLS', day: 1, arrival: '19:30', departure: '19:45', km: 570),
      StopTime(
          code: 'BPL', day: 2, arrival: '05:00', departure: '05:10', km: 1250),
      StopTime(
          code: 'NGP', day: 2, arrival: '12:00', departure: '12:10', km: 1650),
      StopTime(
          code: 'BZA', day: 3, arrival: '03:00', departure: '03:10', km: 2100),
      StopTime(code: 'CAPE', day: 3, arrival: '22:00', km: 3100),
    ];

Berth berth({
  required String coach,
  required int number,
  String type = 'LB',
  Occupancy state = Occupancy.vacant,
  List<VacantSegment> segments = const <VacantSegment>[],
}) =>
    Berth(
      coach: coach,
      number: number,
      type: type,
      state: state,
      segments: segments,
    );

void main() {
  final List<StopTime> stops = jammuToKanyakumari();

  test('one berth free for the whole stretch is a direct plan', () {
    final List<JourneyPlan> plans = JourneyPlanner.plans(
      stops: stops,
      boarding: 0,
      destination: 4, // Jammu Tawi -> Bhopal
      berths: <Berth>[
        berth(
          coach: 'S4',
          number: 23,
          segments: const <VacantSegment>[VacantSegment(from: 0, to: 4)],
        ),
      ],
    );

    expect(plans, isNotEmpty);
    expect(plans.first.blocks, hasLength(1));
    expect(plans.first.blocks.first.isSit, isTrue);
    expect(plans.first.blocks.first.berth!.label, 'S4/23 LB');
    expect(plans.first.standingMinutes, 0);
    expect(plans.first.berthChanges, 0);
  });

  test('the owner example: vacant only in the middle, so part standing', () {
    // Booked Jammu->Delhi (0-3), free Delhi->Bhopal (3-4), booked after.
    final List<JourneyPlan> plans = JourneyPlanner.plans(
      stops: stops,
      boarding: 0,
      destination: 4,
      berths: <Berth>[
        berth(
          coach: 'S4',
          number: 23,
          segments: const <VacantSegment>[
            VacantSegment(from: 3, to: 4),
          ],
        ),
      ],
    );

    final JourneyPlan plan = plans.first;
    expect(plan.blocks, hasLength(2));
    expect(plan.blocks.first.kind, BlockKind.stand);
    expect(plan.blocks.first.from, 0);
    expect(plan.blocks.first.to, 3);
    expect(plan.blocks.last.kind, BlockKind.sit);
    expect(plan.blocks.last.from, 3);
    expect(plan.blocks.last.to, 4);
    expect(plan.standingMinutes, greaterThan(0));
    expect(plan.sittingMinutes, greaterThan(0));
  });

  test('no free berth anywhere means an honest all-stand plan', () {
    final List<JourneyPlan> plans = JourneyPlanner.plans(
      stops: stops,
      boarding: 0,
      destination: 4,
      berths: <Berth>[
        berth(
          coach: 'S4',
          number: 23,
          state: Occupancy.occupied,
          segments: const <VacantSegment>[VacantSegment(from: 0, to: 4)],
        ),
      ],
    );

    expect(plans, isNotEmpty);
    expect(plans.first.hasAnySeat, isFalse);
    expect(plans.first.blocks.every((PlanBlock b) => !b.isSit), isTrue);
    expect(plans.first.standingMinutes, greaterThan(0));
  });

  test('unknown occupancy is never used as a seat', () {
    final List<JourneyPlan> plans = JourneyPlanner.plans(
      stops: stops,
      boarding: 0,
      destination: 4,
      berths: <Berth>[
        berth(
          coach: 'S4',
          number: 23,
          state: Occupancy.unknown,
          segments: const <VacantSegment>[VacantSegment(from: 0, to: 4)],
        ),
      ],
    );
    expect(plans.first.hasAnySeat, isFalse);
  });

  test('two vacancies separated by an occupied stretch are not merged', () {
    final List<JourneyPlan> plans = JourneyPlanner.plans(
      stops: stops,
      boarding: 0,
      destination: 4,
      berths: <Berth>[
        berth(
          coach: 'S4',
          number: 23,
          segments: const <VacantSegment>[
            VacantSegment(from: 0, to: 1),
            VacantSegment(from: 2, to: 4),
          ],
        ),
      ],
    );

    final JourneyPlan plan = plans.first;
    expect(plan.blocks.length, greaterThanOrEqualTo(3));
    expect(plan.standingMinutes, greaterThan(0));
  });

  test('a seat change mid journey is counted', () {
    final List<JourneyPlan> plans = JourneyPlanner.plans(
      stops: stops,
      boarding: 0,
      destination: 4,
      berths: <Berth>[
        berth(
          coach: 'S4',
          number: 23,
          segments: const <VacantSegment>[VacantSegment(from: 0, to: 2)],
        ),
        berth(
          coach: 'S4',
          number: 24,
          segments: const <VacantSegment>[VacantSegment(from: 2, to: 4)],
        ),
      ],
    );

    final JourneyPlan plan = plans.first;
    expect(plan.sittingMinutes, greaterThan(0));
    expect(plan.berthChanges, 1);
  });

  test('boarding and destination the same is refused with a clear message', () {
    expect(
      () => JourneyPlanner.plans(
        stops: stops,
        boarding: 2,
        destination: 2,
        berths: const <Berth>[],
      ),
      throwsA(isA<PlanError>()),
    );
  });

  test('a station that is not on the route is refused', () {
    expect(
      () => JourneyPlanner.plans(
        stops: stops,
        boarding: 0,
        destination: 99,
        berths: const <Berth>[],
      ),
      throwsA(isA<PlanError>()),
    );
  });

  test('a seat that starts exactly at the boarding station is used', () {
    final List<JourneyPlan> plans = JourneyPlanner.plans(
      stops: stops,
      boarding: 3,
      destination: 5,
      berths: <Berth>[
        berth(
          coach: 'B2',
          number: 7,
          type: 'MB',
          segments: const <VacantSegment>[VacantSegment(from: 3, to: 5)],
        ),
      ],
    );
    expect(plans.first.hasAnySeat, isTrue);
    expect(plans.first.blocks.first.from, 3);
  });

  test('a lower berth is preferred over an upper one', () {
    final List<JourneyPlan> plans = JourneyPlanner.plans(
      stops: stops,
      boarding: 0,
      destination: 2,
      berths: <Berth>[
        berth(
          coach: 'S1',
          number: 1,
          type: 'UB',
          segments: const <VacantSegment>[VacantSegment(from: 0, to: 2)],
        ),
        berth(
          coach: 'S1',
          number: 2,
          type: 'LB',
          segments: const <VacantSegment>[VacantSegment(from: 0, to: 2)],
        ),
      ],
    );
    expect(plans.first.blocks.first.berth!.type, 'LB');
  });

  test('a two-day run uses the origin date for the chart', () {
    // Boarding at BPL happens on day 2 of the run.
    final DateTime origin = JourneyPlanner.originDate(
      boardingDate: DateTime(2026, 12, 20),
      boardingDay: 2,
    );
    expect(origin, DateTime(2026, 12, 19));
  });

  test('a large chart stays fast: 1,500 berths over 70 stops', () {
    final List<StopTime> long = List<StopTime>.generate(
      71,
      (int i) => StopTime(
        code: 'S$i',
        day: 1 + i ~/ 24,
        arrival: '${(i % 24).toString().padLeft(2, '0')}:00',
        departure: '${(i % 24).toString().padLeft(2, '0')}:05',
        km: i * 50,
      ),
    );
    final List<Berth> many = List<Berth>.generate(1500, (int i) {
      final int start = i % 40;
      return berth(
        coach: 'S${i ~/ 72 + 1}',
        number: i % 72 + 1,
        type: i.isEven ? 'LB' : 'UB',
        segments: <VacantSegment>[VacantSegment(from: start, to: start + 20)],
      );
    });

    final Stopwatch watch = Stopwatch()..start();
    final List<JourneyPlan> plans = JourneyPlanner.plans(
      stops: long,
      boarding: 0,
      destination: 70,
      berths: many,
    );
    watch.stop();

    expect(plans, isNotEmpty);
    expect(
      watch.elapsedMilliseconds,
      lessThan(200),
      reason: 'planner took ${watch.elapsedMilliseconds} ms',
    );
  });
}
