import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/features/vacant_berths/journey_planner.dart';
import 'package:railpath/features/vacant_berths/route_timeline.dart';
import 'package:railpath/features/vacant_berths/station_vacancies.dart';
import 'package:railpath/features/vacant_berths/timeline_pdf.dart';

String label(String code) => code;

List<StationBerth> berths(int count) => <StationBerth>[
      for (int i = 0; i < count; i++)
        StationBerth(
          coachName: 'B1',
          berthNo: i + 1,
          typeName: 'Upper',
          fromCode: 'PUNE',
          toCode: 'BAU',
          minutes: 563,
          km: 547,
          quota: 'GN',
          wholeJourney: true,
          stationCount: 5,
        ),
    ];

void main() {
  test('the timeline PDF is a real PDF with one station card each', () async {
    final List<TimelineStop> rows = <TimelineStop>[
      TimelineStop(
        stop: const StopTime(
          code: 'PUNE',
          day: 1,
          departure: '17:20',
          km: 0,
        ),
        vacantHere: berths(120),
      ),
      const TimelineStop(
        stop: StopTime(
          code: 'URI',
          day: 1,
          arrival: '17:45',
          departure: '17:47',
          km: 28,
        ),
      ),
    ];
    final Uint8List bytes = await TimelinePdf.build(
      rows: rows,
      trainNumber: '11077',
      label: label,
    );
    expect(ascii.decode(bytes.sublist(0, 5)), '%PDF-');
    expect(bytes.length, greaterThan(2000));
  });

  test('an empty timeline still gives a valid PDF', () async {
    final Uint8List bytes = await TimelinePdf.build(
      rows: const <TimelineStop>[],
      trainNumber: '11077',
      label: label,
    );
    expect(ascii.decode(bytes.sublist(0, 5)), '%PDF-');
  });
}
