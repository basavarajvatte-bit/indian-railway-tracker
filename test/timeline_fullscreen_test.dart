import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/features/vacant_berths/journey_planner.dart';
import 'package:railpath/features/vacant_berths/route_drawer.dart';
import 'package:railpath/features/vacant_berths/route_timeline.dart';
import 'package:railpath/features/vacant_berths/timeline_fullscreen.dart';

List<TimelineStop> rows(int count) => <TimelineStop>[
      for (int i = 0; i < count; i++)
        TimelineStop(
          stop: StopTime(code: 'S$i', day: 1, km: i * 10),
        ),
    ];

Widget harness({List<TimelineStop>? stops, void Function(String)? onPick}) {
  final List<TimelineStop> list = stops ?? rows(12);
  return MaterialApp(
    home: Scaffold(
      body: Builder(
        builder: (BuildContext context) => IconButton(
          tooltip: 'Poori screen',
          icon: const Icon(Icons.open_in_full),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => TimelineFullscreen(
                rows: list,
                trainNumber: '22159',
                onPick: onPick,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('the Poori screen icon opens the full screen page', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(harness());
    await tester.tap(find.byIcon(Icons.open_in_full));
    await tester.pumpAndSettle();
    expect(find.byType(TimelineFullscreen), findsOneWidget);
    expect(find.textContaining('22159'), findsOneWidget);
  });

  testWidgets('the list scrolls', (WidgetTester tester) async {
    await tester.pumpWidget(harness());
    await tester.tap(find.byIcon(Icons.open_in_full));
    await tester.pumpAndSettle();

    final Finder list = find.byType(ListView).last;
    final ScrollableState state = tester.state<ScrollableState>(
      find.descendant(of: list, matching: find.byType(Scrollable)),
    );
    expect(state.position.pixels, 0);

    await tester.drag(list, const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(state.position.pixels, greaterThan(0));
  });

  testWidgets('tapping a station calls onPick', (WidgetTester tester) async {
    final List<String> picked = <String>[];
    await tester.pumpWidget(harness(onPick: picked.add));
    await tester.tap(find.byIcon(Icons.open_in_full));
    await tester.pumpAndSettle();

    await tester.tap(find.text('S0').first);
    await tester.pumpAndSettle();
    expect(picked, <String>['S0']);
  });

  testWidgets('back returns to the screen behind', (WidgetTester tester) async {
    await tester.pumpWidget(harness());
    await tester.tap(find.byIcon(Icons.open_in_full));
    await tester.pumpAndSettle();
    expect(find.byType(TimelineFullscreen), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(TimelineFullscreen), findsNothing);
    expect(find.byIcon(Icons.open_in_full), findsOneWidget);
  });

  testWidgets('swiping left opens the route list', (WidgetTester tester) async {
    await tester.pumpWidget(harness());
    await tester.tap(find.byIcon(Icons.open_in_full));
    await tester.pumpAndSettle();
    expect(find.byType(RouteDrawer), findsNothing);

    await tester.fling(find.byType(ListView).last, const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.byType(RouteDrawer), findsOneWidget);
    expect(find.textContaining('(0 km)'), findsOneWidget);
    expect(find.textContaining('(10 km)'), findsOneWidget);
  });

  testWidgets('the route list icon opens the same list', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(harness());
    await tester.tap(find.byIcon(Icons.open_in_full));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.format_list_numbered));
    await tester.pumpAndSettle();
    expect(find.byType(RouteDrawer), findsOneWidget);
  });

  test('route list time and title', () {
    const TimelineStop first = TimelineStop(
      stop: StopTime(code: 'A', day: 1, departure: '13:05'),
    );
    const TimelineStop late = TimelineStop(
      stop: StopTime(code: 'B', day: 2, arrival: '00:10', km: 700),
    );
    const TimelineStop noKm = TimelineStop(
      stop: StopTime(code: 'C', day: 1, arrival: '09:00'),
    );
    String label(String c) => c;
    expect(routeDrawerTime(first), '1:05 PM');
    expect(routeDrawerTime(late), '12:10 AM · day 2');
    expect(routeDrawerTitle(first, 0, label), 'A (0 km)');
    expect(routeDrawerTitle(late, 5, label), 'B (700 km)');
    expect(routeDrawerTitle(noKm, 3, label), 'C');
  });
}
