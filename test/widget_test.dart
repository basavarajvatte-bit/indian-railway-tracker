import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/app.dart';
import 'package:railpath/localization/app_strings.dart';
import 'package:railpath/localization/locale_registry.dart';
import 'package:railpath/screens/live/live_status_screen.dart';
import 'package:railpath/screens/pnr/pnr_screen.dart';

Widget wrap(Widget child, {Locale? locale}) {
  return ProviderScope(
    child: MaterialApp(
      locale: locale,
      supportedLocales: LocaleRegistry.supportedLocales,
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        AppStrings.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: child,
    ),
  );
}

void main() {
  testWidgets('home shows the four entry points', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: RailPathApp()));
    await tester.pumpAndSettle();

    expect(find.text('Search trains'), findsOneWidget);
    expect(find.text('Live status'), findsWidgets);
    expect(find.text('PNR status'), findsOneWidget);
    expect(find.text('Station board'), findsOneWidget);
  });

  testWidgets('home says live data is not connected', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: RailPathApp()));
    await tester.pumpAndSettle();

    expect(find.textContaining('not connected yet'), findsOneWidget);
  });

  testWidgets('live status screen shows the honest unavailable state', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(wrap(const LiveStatusScreen()));
    await tester.pumpAndSettle();

    expect(
      find.text('Not available from an authorised source'),
      findsOneWidget,
    );
    expect(find.textContaining('enquiry.indianrail.gov.in'), findsOneWidget);
  });

  testWidgets('pnr screen offers no input while no source is configured', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(wrap(const PnrScreen()));
    await tester.pumpAndSettle();

    // With no provider there is nothing to submit to, so the screen must not
    // invite a PNR at all: no field, no button, just the honest state.
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Check status'), findsNothing);
    expect(
      find.text('Not available from an authorised source'),
      findsOneWidget,
    );
  });

  testWidgets('the app renders in Hindi', (WidgetTester tester) async {
    await tester.pumpWidget(
      wrap(const LiveStatusScreen(), locale: const Locale('hi')),
    );
    await tester.pumpAndSettle();

    expect(find.text('किसी अधिकृत स्रोत से उपलब्ध नहीं'), findsOneWidget);
  });
}
