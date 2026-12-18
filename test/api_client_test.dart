import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:railpath/core/errors/app_failure.dart';
import 'package:railpath/models/data_meta.dart';
import 'package:railpath/services/api_client.dart';

ApiClient clientReturning(
  Object body, {
  int status = 200,
  String baseUrl = 'https://example.test',
}) {
  final MockClient mock = MockClient((http.Request request) async {
    final String payload = body is String ? body : jsonEncode(body);
    return http.Response(
      payload,
      status,
      headers: <String, String>{'content-type': 'application/json'},
    );
  });
  return ApiClient(client: mock, baseUrl: baseUrl);
}

void main() {
  test('parses the envelope and its provenance', () async {
    final ApiClient api = clientReturning(<String, dynamic>{
      'data': <String, dynamic>{'trainNumber': '12951', 'delayMinutes': 12},
      'meta': <String, dynamic>{
        'source': 'railradar',
        'kind': 'live',
        'fetchedAt': '2026-12-19T09:41:00Z',
        'confidence': 'high',
        'cached': false,
      },
    });

    final ApiResponse response = await api.get('/v1/live/12951');

    expect(response.data['trainNumber'], '12951');
    expect(response.meta.source, 'railradar');
    expect(response.meta.kind, DataKind.live);
    expect(response.meta.confidence, Confidence.high);
  });

  test('a timetable-only answer stays scheduled, not live', () async {
    final ApiClient api = clientReturning(<String, dynamic>{
      'data': <String, dynamic>{'trainNumber': '12951', 'isLive': false},
      'meta': <String, dynamic>{
        'source': 'railradar',
        'kind': 'scheduled',
        'fetchedAt': '2026-12-19T09:41:00Z',
      },
    });

    final ApiResponse response = await api.get('/v1/live/12951');
    expect(response.meta.kind, DataKind.scheduled);
    expect(response.meta.effectiveKind(), DataKind.scheduled);
  });

  test(
    '503 becomes DataUnavailableFailure, which is not retried as an error',
    () async {
      final ApiClient api = clientReturning(<String, dynamic>{
        'data': null,
        'meta': <String, dynamic>{
          'source': 'none',
          'kind': 'unavailable',
          'error': 'provider_not_configured',
          'message':
              'No authorised data provider is configured on this deployment.',
        },
      }, status: 503);

      expect(
        () => api.get('/v1/live/12951'),
        throwsA(isA<DataUnavailableFailure>()),
      );
    },
  );

  test('429 becomes RateLimitedFailure with the server message', () async {
    final ApiClient api = clientReturning(<String, dynamic>{
      'data': null,
      'meta': <String, dynamic>{
        'source': 'none',
        'kind': 'unavailable',
        'error': 'quota_exceeded',
        'message': 'The daily request budget for the free plan is used up.',
      },
    }, status: 429);

    await expectLater(
      api.get('/v1/live/12951'),
      throwsA(
        isA<RateLimitedFailure>().having(
          (RateLimitedFailure f) => f.message,
          'message',
          contains('daily'),
        ),
      ),
    );
  });

  test('unreadable body becomes ServerFailure, not a crash', () async {
    final ApiClient api = clientReturning(
      '<html>502 Bad Gateway</html>',
      status: 502,
    );
    expect(() => api.get('/v1/live/12951'), throwsA(isA<ServerFailure>()));
  });

  test('no backend configured fails before any request', () async {
    bool called = false;
    final MockClient mock = MockClient((http.Request request) async {
      called = true;
      return http.Response('{}', 200);
    });
    final ApiClient api = ApiClient(client: mock, baseUrl: '');

    expect(api.isConfigured, isFalse);
    await expectLater(
      api.get('/v1/live/12951'),
      throwsA(isA<DataUnavailableFailure>()),
    );
    expect(
      called,
      isFalse,
      reason: 'no request may leave a build with no backend',
    );
  });
}
