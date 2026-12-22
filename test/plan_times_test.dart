import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/features/vacant_berths/journey_planner.dart';
import 'package:railpath/features/vacant_berths/seat_plan_text.dart';

void main() {
  test('minutes read as ghante and min', () {
    expect(durationText(130), '2 ghante 10 min');
    expect(durationText(45), '45 min');
    expect(durationText(120), '2 ghante');
    expect(durationText(0), '');
  });

  test('an overnight leg is measured across the day change', () {
    const StopTime from = StopTime(code: 'ST', day: 1, departure: '23:50');
    const StopTime to = StopTime(code: 'BRC', day: 2, arrival: '03:40');
    expect(legMinutes(from, to), 230);
  });

  test('a missing time gives null, not a guess', () {
    const StopTime from = StopTime(code: 'ST', day: 1);
    const StopTime to = StopTime(code: 'BRC', day: 2, arrival: '03:40');
    expect(legMinutes(from, to), isNull);
  });

  test('the bracket carries time, distance and quota', () {
    expect(
      stretchDetail(minutes: 130, km: 145, quota: 'GN'),
      ' (2 ghante 10 min, 145 km, quota GN)',
    );
    expect(
      stretchDetail(minutes: null, km: null, quota: 'TQ'),
      ' (quota TQ)',
    );
  });

  test('a TTE quota says so', () {
    expect(
      stretchDetail(minutes: 60, km: null, quota: 'TTE'),
      ' (1 ghante, quota TTE, TTE hi allot karta hai)',
    );
  });

  test('other quotas are printed as they are, with no note', () {
    expect(
      stretchDetail(minutes: null, km: null, quota: 'SS'),
      ' (quota SS)',
    );
    expect(
      stretchDetail(minutes: null, km: null, quota: 'GNRS'),
      ' (quota GNRS)',
    );
  });
}
