import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/features/vacant_berths/rate_limiter.dart';

void main() {
  test('the gap is one second and the minute cap is thirty', () {
    final ChartRateLimiter limiter = ChartRateLimiter();
    expect(limiter.minGap, const Duration(seconds: 1));
    expect(limiter.maxPerMinute, 30);
  });

  test('two calls are always at least one second apart', () {
    DateTime now = DateTime(2026, 12, 20, 10);
    final ChartRateLimiter limiter = ChartRateLimiter(clock: () => now);

    limiter.recordCall();
    final Duration? wait = limiter.waitFor();
    expect(wait, isNotNull);
    expect(wait! >= const Duration(seconds: 1), isTrue);

    // After the gap has passed there is nothing to wait for.
    now = now.add(const Duration(seconds: 1, milliseconds: 10));
    final Duration? after = limiter.waitFor();
    expect(after == null || after == Duration.zero, isTrue);
  });

  test('the thirty first call in a minute is held back', () {
    DateTime now = DateTime(2026, 12, 20, 10);
    final ChartRateLimiter limiter = ChartRateLimiter(clock: () => now);

    for (int i = 0; i < 30; i++) {
      limiter.recordCall();
      now = now.add(const Duration(seconds: 1));
    }
    // 30 calls are in the last minute, so the next one must wait.
    final Duration? wait = limiter.waitFor();
    expect(wait, isNotNull);
    expect(wait! > Duration.zero, isTrue);
  });
}
