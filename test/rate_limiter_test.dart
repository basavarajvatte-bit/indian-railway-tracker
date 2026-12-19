import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/features/vacant_berths/rate_limiter.dart';

void main() {
  test('a second call inside the minimum gap has to wait', () {
    DateTime now = DateTime(2026, 12, 19, 10);
    final ChartRateLimiter limiter = ChartRateLimiter(clock: () => now);

    expect(limiter.waitFor(), isNull);
    limiter.recordCall();
    expect(limiter.waitFor(), isNotNull);

    now = now.add(const Duration(seconds: 2));
    expect(limiter.waitFor(), isNull);
  });

  test('the thirty-first call in a minute has to wait', () {
    DateTime now = DateTime(2026, 12, 19, 10);
    final ChartRateLimiter limiter = ChartRateLimiter(
      clock: () => now,
      minGap: Duration.zero,
    );

    for (int i = 0; i < 30; i++) {
      limiter.recordCall();
      now = now.add(const Duration(seconds: 1));
    }
    expect(limiter.callsInLastMinute, 30);
    expect(limiter.waitFor(), isNotNull);
  });

  test('an answer is cached for ten minutes, then expires', () {
    DateTime now = DateTime(2026, 12, 19, 10);
    final ChartRateLimiter limiter = ChartRateLimiter(clock: () => now);

    limiter.store('12951|2026-12-19', 'chart');
    expect(limiter.cached<String>('12951|2026-12-19'), 'chart');

    now = now.add(const Duration(minutes: 11));
    expect(limiter.cached<String>('12951|2026-12-19'), isNull);
  });

  test('only one retry is allowed', () {
    final ChartRateLimiter limiter = ChartRateLimiter();
    expect(limiter.mayRetry(1), isTrue);
    expect(limiter.mayRetry(2), isFalse);
  });
}
