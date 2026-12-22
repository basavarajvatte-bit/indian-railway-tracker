import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/core/time_format.dart';

void main() {
  test('midnight and noon read correctly', () {
    expect(formatClock('00:00'), '12:00 AM');
    expect(formatClock('12:00'), '12:00 PM');
  });

  test('the hours either side of noon', () {
    expect(formatClock('00:05'), '12:05 AM');
    expect(formatClock('11:59'), '11:59 AM');
    expect(formatClock('12:30'), '12:30 PM');
    expect(formatClock('13:05'), '1:05 PM');
    expect(formatClock('23:59'), '11:59 PM');
  });

  test('rubbish falls back instead of guessing', () {
    expect(formatClock(null), '--:--');
    expect(formatClock(''), '--:--');
    expect(formatClock('abc'), '--:--');
    expect(formatClock('25:00'), '--:--');
    expect(formatClock('12:99'), '--:--');
  });

  test('a date time is shown in 12 hour form too', () {
    expect(
      formatDateTime12(DateTime(2026, 12, 21, 14, 5)),
      '2:05 PM · 21-12-2026',
    );
    expect(
      formatDateTime12(DateTime(2026, 12, 21, 0, 0)),
      '12:00 AM · 21-12-2026',
    );
  });
}
