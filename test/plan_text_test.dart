import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/features/vacant_berths/journey_planner.dart';
import 'package:railpath/features/vacant_berths/models.dart';
import 'package:railpath/features/vacant_berths/plan_text.dart';

void main() {
  const List<StopTime> stops = <StopTime>[
    StopTime(code: 'JAT', day: 1, departure: '09:00'),
    StopTime(code: 'UMB', day: 1, arrival: '14:00', departure: '14:10'),
    StopTime(code: 'NDLS', day: 1, arrival: '19:30', departure: '19:45'),
    StopTime(code: 'BPL', day: 2, arrival: '05:00'),
  ];
  const List<String> names = <String>[
    'Jammu Tawi',
    'Ambala Cantt',
    'Delhi',
    'Bhopal',
  ];

  JourneyPlan plan(List<PlanBlock> blocks, int standing, int sitting) =>
      JourneyPlan(
        blocks: blocks,
        standingMinutes: standing,
        sittingMinutes: sitting,
        berthChanges: blocks.where((PlanBlock b) => b.isSit).length > 1 ? 1 : 0,
        coachChanges: 0,
        label: 'Sabse kam khade rehna',
      );

  test('the owner example reads as simple steps', () {
    const Berth s4 = Berth(
      coach: 'S4',
      number: 23,
      type: 'LB',
      state: Occupancy.vacant,
      segments: <VacantSegment>[VacantSegment(from: 0, to: 2)],
    );
    const Berth s2 = Berth(
      coach: 'S2',
      number: 8,
      type: 'MB',
      state: Occupancy.vacant,
      segments: <VacantSegment>[VacantSegment(from: 2, to: 3)],
    );

    final List<String> lines = PlanText.steps(
      plan: plan(
        <PlanBlock>[
          const PlanBlock(kind: BlockKind.sit, from: 0, to: 2, berth: s4),
          const PlanBlock(kind: BlockKind.stand, from: 2, to: 3),
          const PlanBlock(kind: BlockKind.sit, from: 2, to: 3, berth: s2),
        ],
        300,
        600,
      ),
      stops: stops,
      stationNames: names,
    );

    expect(lines.first, contains('Jammu Tawi se Delhi'));
    expect(lines.first, contains('dabba S4, berth 23 (Lower)'));
    expect(lines[1], contains('khade raho'));
    expect(lines[2], contains('dabba S2, berth 8 (Middle)'));
  });

  test('the summary says the four numbers in plain words', () {
    final String text = PlanText.summary(
      plan(
        const <PlanBlock>[PlanBlock(kind: BlockKind.stand, from: 0, to: 1)],
        580,
        0,
      ),
    );

    expect(text, contains('Kul safar'));
    expect(text, contains('Khade rehna'));
    expect(text, contains('Seat badalne ki zaroorat nahi'));
  });

  test('a direct seat is described as no seat change', () {
    const Berth berth = Berth(
      coach: 'B1',
      number: 5,
      type: 'SL',
      state: Occupancy.vacant,
      segments: <VacantSegment>[VacantSegment(from: 0, to: 3)],
    );
    const JourneyPlan direct = JourneyPlan(
      blocks: <PlanBlock>[
        PlanBlock(kind: BlockKind.sit, from: 0, to: 3, berth: berth),
      ],
      standingMinutes: 0,
      sittingMinutes: 1200,
      berthChanges: 0,
      coachChanges: 0,
      label: 'Sabse kam khade rehna',
    );

    expect(PlanText.summary(direct), contains('Seat badalne ki zaroorat nahi'));
    expect(
      PlanText.steps(plan: direct, stops: stops, stationNames: names).single,
      contains('Side Lower'),
    );
  });

  test('share text carries the permanent warning', () {
    final String text = PlanText.shareText(
      trainNumber: '12951',
      trainName: 'Rajdhani',
      plan: plan(
        const <PlanBlock>[PlanBlock(kind: BlockKind.stand, from: 0, to: 1)],
        300,
        0,
      ),
      stops: stops,
      stationNames: names,
    );

    expect(text, contains('12951 Rajdhani'));
    expect(text, contains('valid ticket'));
  });
}
