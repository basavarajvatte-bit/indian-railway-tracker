import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/features/vacant_berths/journey_planner.dart';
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
}
