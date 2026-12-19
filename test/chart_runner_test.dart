import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/features/vacant_berths/chart_runner.dart';
import 'package:railpath/features/vacant_berths/rate_limiter.dart';

void main() {
  test('a late answer for an older request never completes the new one',
      () async {
    final List<String> scripts = <String>[];
    final ChartRunner runner = ChartRunner(
      null,
      limiter: ChartRateLimiter(minGap: Duration.zero, maxRetries: 0),
      jsRunner: (String script) async => scripts.add(script),
    );

    // First request is never answered, so it times out and records a timeout.
    final ChartAnswer first = await runner.call(
      path: '/online-charts/api/trainComposition',
      body: <String, Object?>{'trainNo': '22159'},
      timeout: const Duration(milliseconds: 20),
    );
    expect(first.timedOut, isTrue);
    expect(runner.timeouts, contains('/online-charts/api/trainComposition'));

    // Second request starts; the stale id from the first arrives late.
    final Future<ChartAnswer> second = runner.call(
      path: '/online-charts/api/coachComposition',
      body: <String, Object?>{'coach': 'S1'},
      timeout: const Duration(milliseconds: 60),
    );
    await Future<void>.delayed(const Duration(milliseconds: 5));
    runner.onMessage(
      '{"id":"req1","path":"/online-charts/api/trainComposition","status":200,"body":"{\\"late\\":true}"}',
    );

    final ChartAnswer secondAnswer = await second;
    // The stale answer must not have completed it: it still times out.
    expect(secondAnswer.isOk, isFalse);
    expect(secondAnswer.timedOut, isTrue);
  });

  test('an unreadable message fails the request at once', () async {
    final ChartRunner runner = ChartRunner(
      null,
      limiter: ChartRateLimiter(minGap: Duration.zero, maxRetries: 0),
      jsRunner: (String script) async {},
    );

    final Future<ChartAnswer> call = runner.call(
      path: '/online-charts/api/coachComposition',
      body: <String, Object?>{},
      timeout: const Duration(seconds: 30),
    );
    await Future<void>.delayed(const Duration(milliseconds: 5));
    runner.onMessage('not json at all');

    final ChartAnswer answer = await call.timeout(const Duration(seconds: 2));
    expect(answer.status, 0);
    expect(runner.log, contains('unreadable answer -> 0'));
  });

  test('only one retry is ever allowed', () {
    final ChartRateLimiter limiter = ChartRateLimiter();
    expect(limiter.mayRetry(1), isTrue);
    expect(limiter.mayRetry(2), isFalse);
  });

  test('the shape helper gives names only, never a value', () {
    final Object json = <String, dynamic>{
      'bdd': <dynamic>[
        <String, dynamic>{
          'bsd': <dynamic>[
            <String, dynamic>{
              'berthNo': 45,
              'occupancy': false,
              'passengerName': 'Someone'
            },
          ],
        },
      ],
    };

    final List<String> paths = ChartShape.paths(json);

    expect(paths, contains('bdd[0].bsd[0].berthNo'));
    expect(paths.join(','), isNot(contains('45')));
    expect(paths.join(','), isNot(contains('Someone')));
    expect(paths.join(','), isNot(contains('false')));
  });
}
