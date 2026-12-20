import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:railpath/features/vacant_berths/chart_probe.dart';

void main() {
  test('a JSON answer yields field names and a count, never values', () async {
    final MockClient mock = MockClient((http.Request request) async {
      return http.Response(
        jsonEncode(<String, dynamic>{
          'cdd': <dynamic>[
            <String, dynamic>{
              'trainNo': '12951',
              'coach': 'S1',
              'secretToken': 'abc123',
            },
          ],
        }),
        200,
      );
    });
    final ChartProbe probe = ChartProbe(client: mock);

    final ProbeReport report = await probe.run(
      trainNumber: '12951',
      date: '2026-12-19',
    );
    final String text = report.toText();

    expect(report.results.first.statusCode, 200);
    expect(report.results.first.fieldNames, contains('cdd'));
    expect(report.results.first.fieldNames, contains('trainNo'));
    expect(report.results.first.recordCount, 1);

    // The report carries the input and the field names, never a response value.
    expect(text, isNot(contains('abc123')));
    expect(text, contains('fields:'));
    expect(report.anyOk, isTrue);
  });

  test('an HTML captcha page is reported as a captcha, not as data', () async {
    final MockClient mock = MockClient((http.Request request) async {
      return http.Response('<html><body>Enter the captcha</body></html>', 200);
    });
    final ChartProbe probe = ChartProbe(client: mock);

    final ProbeReport report = await probe.run(
      trainNumber: '12951',
      date: '2026-12-19',
    );

    expect(report.results.first.fieldNames.first, contains('captcha'));
    expect(report.results.first.isJson, isFalse);
    // A 200 with an HTML captcha page is not an answer.
    expect(report.anyOk, isFalse);
  });

  test('a network error is reported by type only', () async {
    final MockClient mock = MockClient((http.Request request) async {
      throw const SocketExceptionStub();
    });
    final ChartProbe probe = ChartProbe(client: mock);

    final ProbeReport report = await probe.run(
      trainNumber: '12951',
      date: '2026-12-19',
    );

    expect(report.results.first.statusCode, isNull);
    expect(report.results.first.error, contains('SocketExceptionStub'));
    expect(report.anyOk, isFalse);
  });

  test('every probed path goes through the allowlist', () async {
    final List<String> requested = <String>[];
    final MockClient mock = MockClient((http.Request request) async {
      requested.add(request.url.path);
      return http.Response('{}', 200);
    });
    final ChartProbe probe = ChartProbe(client: mock);

    await probe.run(trainNumber: '12951', date: '2026-12-19');

    expect(requested, hasLength(3));
    for (final String path in requested) {
      expect(path.startsWith('/online-charts/api/'), isTrue);
    }
  });
}

/// A tiny exception that behaves like a socket failure without touching dart:io.
class SocketExceptionStub implements Exception {
  const SocketExceptionStub();

  @override
  String toString() => 'SocketExceptionStub';
}
