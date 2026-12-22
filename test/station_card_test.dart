import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/features/vacant_berths/journey_planner.dart';
import 'package:railpath/features/vacant_berths/route_timeline.dart';
import 'package:railpath/features/vacant_berths/station_vacancies.dart';

const StopTime stop = StopTime(code: 'TNA', day: 1, km: 16);

String label(String code) => 'Thane ($code)';

StationBerth berth(
  int no, {
  String quota = 'GN',
  int? minutes = 70,
  int? km = 75,
}) =>
    StationBerth(
      coachName: 'B1',
      berthNo: no,
      typeName: 'Lower',
      fromCode: 'TNA',
      toCode: 'ROHA',
      minutes: minutes,
      km: km,
      quota: quota,
      wholeJourney: false,
      stationCount: 2,
    );

Widget wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  testWidgets('the pill shows how many berths are free', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        StationCard(
          row: TimelineStop(
            stop: stop,
            vacantHere: <StationBerth>[berth(12), berth(13)],
          ),
          label: label,
        ),
      ),
    );
    expect(find.text('2 berth khali'), findsOneWidget);
    expect(find.text('Thane (TNA)'), findsOneWidget);
  });

  testWidgets('no berth means no pill', (WidgetTester tester) async {
    await tester.pumpWidget(
      wrap(
        const StationCard(
          row: TimelineStop(stop: stop),
          label: label,
        ),
      ),
    );
    expect(find.textContaining('berth khali'), findsNothing);
  });

  testWidgets('three chips show and Pura dekho opens the rest', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        StationCard(
          row: TimelineStop(
            stop: stop,
            vacantHere: <StationBerth>[
              berth(1),
              berth(2),
              berth(3),
              berth(4),
              berth(5),
            ],
          ),
          label: label,
        ),
      ),
    );
    expect(find.textContaining('berth 1 ('), findsOneWidget);
    expect(find.textContaining('berth 3 ('), findsOneWidget);
    expect(find.textContaining('berth 4 ('), findsNothing);
    expect(find.text('Pura dekho (5 berth)'), findsOneWidget);

    await tester.tap(find.text('Pura dekho (5 berth)'));
    await tester.pumpAndSettle();
    expect(find.text('Kam dikhao'), findsOneWidget);
  });

  testWidgets('the TTE quota carries the note', (WidgetTester tester) async {
    await tester.pumpWidget(
      wrap(
        StationCard(
          row: TimelineStop(
            stop: stop,
            vacantHere: <StationBerth>[berth(1, quota: 'TTE')],
          ),
          label: label,
        ),
      ),
    );
    expect(find.textContaining('TTE hi allot karta hai'), findsOneWidget);
  });

  testWidgets('a missing time and distance leave those parts out', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        StationCard(
          row: TimelineStop(
            stop: stop,
            vacantHere: <StationBerth>[berth(1, minutes: null, km: null)],
          ),
          label: label,
        ),
      ),
    );
    expect(find.textContaining('tak'), findsOneWidget);
    // The station line has its own 16 km; the berth chip must not add 75 km.
    expect(find.textContaining('75 km'), findsNothing);
  });

  testWidgets('three stations give three cards', (WidgetTester tester) async {
    await tester.pumpWidget(
      wrap(
        RouteTimeline(
          rows: <TimelineStop>[
            TimelineStop(
              stop: const StopTime(code: 'A', day: 1, km: 0),
              vacantHere: <StationBerth>[berth(1)],
            ),
            const TimelineStop(stop: StopTime(code: 'B', day: 1, km: 40)),
            TimelineStop(
              stop: const StopTime(code: 'C', day: 1, km: 90),
              vacantHere: <StationBerth>[berth(2)],
            ),
          ],
          label: label,
        ),
      ),
    );
    expect(find.byType(StationCard), findsNWidgets(3));
    expect(find.text('1 berth khali'), findsNWidgets(2));
  });

  testWidgets('tapping the station picks it, as the old row did',
      (WidgetTester tester) async {
    final List<String> picked = <String>[];
    await tester.pumpWidget(wrap(StationCard(
      row: TimelineStop(stop: stop, vacantHere: <StationBerth>[berth(1)]),
      label: label,
      onTap: picked.add,
    )));

    await tester.tap(find.text('Thane (TNA)'));
    await tester.pumpAndSettle();
    expect(picked, <String>['TNA']);
  });

  testWidgets('the Pura dekho button does not pick the station',
      (WidgetTester tester) async {
    final List<String> picked = <String>[];
    await tester.pumpWidget(wrap(StationCard(
      row: TimelineStop(
        stop: stop,
        vacantHere: <StationBerth>[berth(1), berth(2), berth(3), berth(4)],
      ),
      label: label,
      onTap: picked.add,
    )));

    await tester.tap(find.text('Pura dekho (4 berth)'));
    await tester.pumpAndSettle();
    expect(picked, isEmpty);
  });

  testWidgets('a tap works even before any berth data exists',
      (WidgetTester tester) async {
    final List<String> picked = <String>[];
    await tester.pumpWidget(wrap(const StationCard(
      row: TimelineStop(stop: stop),
      label: label,
    )));
    // No onTap given: nothing to call, and nothing throws.
    expect(find.text('Thane (TNA)'), findsOneWidget);

    await tester.pumpWidget(wrap(StationCard(
      row: const TimelineStop(stop: stop),
      label: label,
      onTap: picked.add,
    )));
    await tester.tap(find.text('Thane (TNA)'));
    await tester.pumpAndSettle();
    expect(picked, <String>['TNA']);
  });
}
