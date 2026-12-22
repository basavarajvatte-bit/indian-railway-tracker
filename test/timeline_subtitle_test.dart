import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/features/vacant_berths/route_timeline.dart';

void main() {
  test('a known distance is shown', () {
    expect(stationSubtitle(km: 145), '145 km');
  });

  test('a missing distance leaves the line out, no placeholder', () {
    expect(stationSubtitle(), '');
    expect(stationSubtitle(passed: true), 'nikal gayi');
  });

  test('a passed station keeps its distance and the note', () {
    expect(stationSubtitle(km: 16, passed: true), '16 km  ·  nikal gayi');
  });
}
