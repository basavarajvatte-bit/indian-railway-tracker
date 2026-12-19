import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/features/vacant_berths/chart_runner.dart';
import 'package:railpath/features/vacant_berths/rate_limiter.dart';

void main() {
  test('a late answer for an older request is ignored', () {
    expect(ChartRunner.acceptsAnswer('req2', 'req1'), isFalse);
    expect(ChartRunner.acceptsAnswer('req2', 'req2'), isTrue);
    expect(ChartRunner.acceptsAnswer('', 'req2'), isFalse);
  });

  test('only one retry is ever allowed', () {
    final ChartRateLimiter limiter = ChartRateLimiter();
    expect(limiter.mayRetry(1), isTrue);
    expect(limiter.mayRetry(2), isFalse);
  });

  test('an answer reports timeout and status separately', () {
    const ChartAnswer timedOut = ChartAnswer(
      path: '/online-charts/api/coachComposition',
      status: 0,
      body: '',
      id: 'req3',
      timedOut: true,
    );
    expect(timedOut.isOk, isFalse);
    expect(timedOut.timedOut, isTrue);
    expect(timedOut.id, 'req3');
  });

  test('a good answer is recognised as ok', () {
    const ChartAnswer good = ChartAnswer(
      path: '/online-charts/api/coachComposition',
      status: 200,
      body: '{"bdd":[]}',
      id: 'req4',
    );
    expect(good.isOk, isTrue);
    expect(good.json, isA<Map<String, dynamic>>());
  });
}
