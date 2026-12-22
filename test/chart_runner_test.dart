import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/features/vacant_berths/chart_runner.dart';
import 'package:railpath/features/vacant_berths/seat_plan_screen.dart';
import 'package:railpath/features/vacant_berths/rate_limiter.dart';

void main() {
  test(
    'a late answer for an older request never completes the new one',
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
    },
  );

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

  test('the debug report has field names and counts, no passenger values', () {
    const ChartAnswer answer = ChartAnswer(
      path: '/online-charts/api/coachComposition',
      status: 200,
      id: 'req1',
      body:
          '{"bdd":[{"bsd":[{"berthNo":45,"occupancy":false,'
          '"passengerName":"Ramesh","passengerAge":44,"pnr":"1234567890"}]}]}',
    );

    final String report = buildSeatPlanReport(
      train: '22159',
      from: 'SUR',
      to: 'KOU',
      date: '2026-12-20',
      log: <String>['/online-charts/api/coachComposition -> 200'],
      answers: const <ChartAnswer>[answer],
      timeouts: const <String>['/online-charts/api/trainComposition'],
      coachCount: 10,
    );

    expect(report, contains('coaches answered: 1 of 10'));
    expect(report, contains('timeouts: /online-charts/api/trainComposition'));
    expect(report, contains('1 berths'));
    expect(report, contains('bsd:'));

    // Values never appear.
    expect(report, isNot(contains('Ramesh')));
    expect(report, isNot(contains('44')));
    expect(report, isNot(contains('1234567890')));
    // occupancy is allowlisted, so its value may appear; passenger data may not.
    expect(report, isNot(contains('passengerName')));
  });

  test('the report header carries the first seven characters of the build', () {
    expect(shortBuildSha('abcdef1234567'), 'abcdef1');
    expect(shortBuildSha('local'), 'local');

    final String report = buildSeatPlanReport(
      train: '22159',
      from: 'SUR',
      to: 'KOU',
      date: '2026-12-20',
      log: const <String>[],
      answers: const <ChartAnswer>[],
      timeouts: const <String>[],
      coachCount: 0,
    );
    expect(report, contains('RailPath seat-plan debug'));
    expect(report, contains('build: '));
  });

  test(
    'the report takes the coachComposition answers, not trainComposition',
    () {
      const ChartAnswer composition = ChartAnswer(
        path: '/online-charts/api/trainComposition',
        status: 200,
        body: '{"cdd":[{"coachName":"S1"}],"trainNo":"22159"}',
      );
      const ChartAnswer coach = ChartAnswer(
        path: '/online-charts/api/coachComposition',
        status: 200,
        body: '{"coachName":"S4","bdd":[{"bsd":[{"berthNo":45,"occupancy":false}]}]}',
      );

      final String report = buildSeatPlanReport(
        train: '22159',
        from: 'SUR',
        to: 'KOU',
        date: '2026-12-20',
        log: const <String>[],
        answers: const <ChartAnswer>[composition, coach],
        timeouts: const <String>[],
        coachCount: 10,
      );

      expect(report, contains('coach: S4 · 1 berths'));
      expect(report, contains('sample berths:'));
      expect(report, contains('bsd:'));
      // The composition answer must not fill the berth section.
      // The composition answer must not fill the berth section.
      expect(report, isNot(contains('coach: S1')));
    },
  );

  test(
    'the report compares the page count and lists berth 1-8 for S and B',
    () {
      const ChartAnswer composition = ChartAnswer(
        path: '/online-charts/api/trainComposition',
        status: 200,
        body:
            '{"cdd":[{"coachName":"S4","vacantBerths":10},'
            '{"coachName":"B1","vacantBerths":20}]}',
      );
      const ChartAnswer sleeper = ChartAnswer(
        path: '/online-charts/api/coachComposition',
        status: 200,
        body:
            '{"coachName":"S4","bdd":['
            '{"berthNo":1,"berthCode":"L","bsd":[{"occupancy":false}]},'
            '{"berthNo":2,"berthCode":"M","bsd":[{"occupancy":true}]}]}',
      );
      const ChartAnswer thirdAc = ChartAnswer(
        path: '/online-charts/api/coachComposition',
        status: 200,
        body:
            '{"coachName":"B1","bdd":['
            '{"berthNo":1,"berthCode":"L","bsd":[{"occupancy":true}]},'
            '{"berthNo":2,"berthCode":"U","bsd":[{"occupancy":false}]}]}',
      );

      final String report = buildSeatPlanReport(
        train: '12138',
        from: 'BRZ',
        to: 'CSTM',
        date: '2026-12-20',
        log: const <String>[],
        answers: const <ChartAnswer>[composition, sleeper, thirdAc],
        timeouts: const <String>[],
        coachCount: 2,
      );

      expect(
        report,
        contains('coach S4: cdd.vacantBerths = 10, hamare hisab se = 1'),
      );
      expect(
        report,
        contains('coach B1: cdd.vacantBerths = 20, hamare hisab se = 1'),
      );
      expect(report, contains('berth 1-8: 1=L, 2=M'));
      expect(report, contains('berth 1-8: 1=L, 2=U'));
    },
  );

  test('the report says how long the whole lookup took', () {
    final String report = buildSeatPlanReport(
      train: '12138',
      from: 'BRZ',
      to: 'CSTM',
      date: '2026-12-20',
      log: const <String>[],
      answers: const <ChartAnswer>[],
      timeouts: const <String>[],
      coachCount: 0,
      readSeconds: 42,
    );
    expect(report, contains('read time: 42 seconds'));
  });

  test('coaches answered counts only coachComposition answers', () {
    const ChartAnswer composition = ChartAnswer(
      path: '/online-charts/api/trainComposition',
      status: 200,
      body: '{"cdd":[{"coachName":"B1"}],"chartStatusResponseDto":{"chartOneFlag":true}}',
    );
    const ChartAnswer coach = ChartAnswer(
      path: '/online-charts/api/coachComposition',
      status: 200,
      body: '{"coachName":"B1","bdd":[{"berthNo":1,"berthCode":"L","bsd":[]}]}',
    );

    final String report = buildSeatPlanReport(
      train: '16345',
      from: 'VEER',
      to: 'TVC',
      date: '2026-12-21',
      log: const <String>[],
      answers: const <ChartAnswer>[composition, coach],
      timeouts: const <String>[],
      coachCount: 1,
    );

    expect(report, contains('coaches answered: 1 of 1'));
    expect(report, isNot(contains('2 of 1')));
  });

  test('the chart flags and the error are printed with their values', () {
    const ChartAnswer composition = ChartAnswer(
      path: '/online-charts/api/trainComposition',
      status: 200,
      body:
          '{"chartStatusResponseDto":{"chartOneFlag":true,"chartTwoFlag":false,'
          '"messageType":"C","chartStatus":"PREPARED","messageIndex":3,'
          '"remoteStationCode":"VEER"},"error":null}',
    );

    final String report = buildSeatPlanReport(
      train: '16345',
      from: 'VEER',
      to: 'TVC',
      date: '2026-12-21',
      log: const <String>[],
      answers: const <ChartAnswer>[composition],
      timeouts: const <String>[],
      coachCount: 0,
    );

    expect(report, contains('chartOneFlag = true'));
    expect(report, contains('chartTwoFlag = false'));
    expect(report, contains('messageType = C'));
    expect(report, contains('chartStatus = PREPARED'));
    expect(report, contains('messageIndex = 3'));
    expect(report, contains('remoteStationCode = VEER'));
    expect(report, contains('error = null'));
  });

  test('the shape helper gives names only, never a value', () {
    final Object json = <String, dynamic>{
      'bdd': <dynamic>[
        <String, dynamic>{
          'bsd': <dynamic>[
            <String, dynamic>{
              'berthNo': 45,
              'occupancy': false,
              'passengerName': 'Someone',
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
