import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/features/vacant_berths/models.dart';
import 'package:railpath/features/vacant_berths/vacancy_engine.dart';

List<StopPoint> stops(int count) => List<StopPoint>.generate(
      count,
      (int i) => StopPoint(code: 'S$i', km: i * 100),
    );

void main() {
  group('vacant segments', () {
    test('a berth nobody booked is vacant for the whole route', () {
      final List<VacantSegment> gaps = VacancyEngine.vacantSegments(
        bookings: const <BerthBooking>[],
        stopCount: 5,
        stops: stops(5),
      );
      expect(gaps, hasLength(1));
      expect(gaps.first.from, 0);
      expect(gaps.first.to, 4);
      expect(gaps.first.km, 400);
    });

    test('a berth booked end to end has no gap at all', () {
      expect(
        VacancyEngine.vacantSegments(
          bookings: const <BerthBooking>[BerthBooking(from: 0, to: 4)],
          stopCount: 5,
        ),
        isEmpty,
      );
    });

    test('booked at the first stop only leaves the rest free', () {
      final List<VacantSegment> gaps = VacancyEngine.vacantSegments(
        bookings: const <BerthBooking>[BerthBooking(from: 0, to: 1)],
        stopCount: 5,
      );
      expect(gaps, hasLength(1));
      expect(gaps.first.from, 1);
      expect(gaps.first.to, 4);
    });

    test('booked at the last stop only leaves the start free', () {
      final List<VacantSegment> gaps = VacancyEngine.vacantSegments(
        bookings: const <BerthBooking>[BerthBooking(from: 3, to: 4)],
        stopCount: 5,
      );
      expect(gaps.single.from, 0);
      expect(gaps.single.to, 3);
    });

    test('two separate gaps stay two gaps, never merged', () {
      final List<VacantSegment> gaps = VacancyEngine.vacantSegments(
        bookings: const <BerthBooking>[
          BerthBooking(from: 1, to: 2),
          BerthBooking(from: 3, to: 4),
        ],
        stopCount: 5,
      );
      expect(gaps, hasLength(2));
      expect(gaps[0].from, 0);
      expect(gaps[0].to, 1);
      expect(gaps[1].from, 2);
      expect(gaps[1].to, 3);
    });

    test('unknown occupancy is never shown as vacant', () {
      expect(
        VacancyEngine.vacantSegments(
          bookings: const <BerthBooking>[
            BerthBooking(from: 1, to: 2, occupancy: Occupancy.unknown),
          ],
          stopCount: 5,
        ),
        isEmpty,
      );
    });

    test('a booking that starts and ends at the same stop is ignored', () {
      final List<VacantSegment> gaps = VacancyEngine.vacantSegments(
        bookings: const <BerthBooking>[BerthBooking(from: 2, to: 2)],
        stopCount: 5,
      );
      expect(gaps.single.from, 0);
      expect(gaps.single.to, 4);
    });

    test('without a schedule the distance is unknown, not zero', () {
      final List<VacantSegment> gaps = VacancyEngine.vacantSegments(
        bookings: const <BerthBooking>[],
        stopCount: 5,
      );
      expect(gaps.single.km, isNull);
    });

    test('a long route still produces sane gaps', () {
      final List<VacantSegment> gaps = VacancyEngine.vacantSegments(
        bookings: <BerthBooking>[
          for (int i = 0; i < 60; i += 4) BerthBooking(from: i, to: i + 2),
        ],
        stopCount: 61,
      );
      expect(gaps, isNotEmpty);
      for (final VacantSegment gap in gaps) {
        expect(gap.to, greaterThan(gap.from));
      }
    });
  });

  group('seat hopping', () {
    Berth berth(String coach, int number, List<VacantSegment> segments) =>
        Berth(
          coach: coach,
          number: number,
          type: 'LB',
          state: Occupancy.vacant,
          segments: segments,
        );

    test('one berth free for the whole trip is a direct plan', () {
      final List<SeatPlan> plans = VacancyEngine.planSeatHopping(
        berths: <Berth>[
          berth('S1', 1, const <VacantSegment>[VacantSegment(from: 0, to: 5)]),
        ],
        from: 0,
        to: 5,
      );
      expect(plans, hasLength(1));
      expect(plans.first.isDirect, isTrue);
      expect(plans.first.changes, 0);
    });

    test('two berths can be joined into one journey', () {
      final List<SeatPlan> plans = VacancyEngine.planSeatHopping(
        berths: <Berth>[
          berth('S1', 1, const <VacantSegment>[VacantSegment(from: 0, to: 2)]),
          berth('S1', 2, const <VacantSegment>[VacantSegment(from: 2, to: 5)]),
        ],
        from: 0,
        to: 5,
      );
      expect(plans, isNotEmpty);
      expect(plans.first.legs, hasLength(2));
      expect(plans.first.changes, 1);
      expect(plans.first.legs[0].to, plans.first.legs[1].from);
    });

    test('fewest changes wins', () {
      final List<SeatPlan> plans = VacancyEngine.planSeatHopping(
        berths: <Berth>[
          berth('S1', 1, const <VacantSegment>[VacantSegment(from: 0, to: 3)]),
          berth('S1', 2, const <VacantSegment>[VacantSegment(from: 3, to: 5)]),
          berth('S2', 9, const <VacantSegment>[VacantSegment(from: 0, to: 5)]),
        ],
        from: 0,
        to: 5,
      );
      expect(plans.first.legs, hasLength(1));
      expect(plans.first.legs.first.berth.coach, 'S2');
    });

    test('a gap in the middle means no plan, not a broken plan', () {
      final List<SeatPlan> plans = VacancyEngine.planSeatHopping(
        berths: <Berth>[
          berth('S1', 1, const <VacantSegment>[VacantSegment(from: 0, to: 2)]),
          berth('S1', 2, const <VacantSegment>[VacantSegment(from: 3, to: 5)]),
        ],
        from: 0,
        to: 5,
      );
      expect(plans, isEmpty);
    });

    test('an occupied berth is never used', () {
      final List<SeatPlan> plans = VacancyEngine.planSeatHopping(
        berths: <Berth>[
          const Berth(
            coach: 'S1',
            number: 1,
            type: 'LB',
            state: Occupancy.occupied,
            segments: <VacantSegment>[VacantSegment(from: 0, to: 5)],
          ),
        ],
        from: 0,
        to: 5,
      );
      expect(plans, isEmpty);
    });

    test('asking for the same station twice returns nothing', () {
      expect(
        VacancyEngine.planSeatHopping(
          berths: <Berth>[
            berth('S1', 1, const <VacantSegment>[
              VacantSegment(from: 0, to: 5),
            ]),
          ],
          from: 3,
          to: 3,
        ),
        isEmpty,
      );
    });
  });
}
