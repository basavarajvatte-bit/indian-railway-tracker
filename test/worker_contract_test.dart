import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:railpath/core/config/app_config.dart';
import 'package:railpath/services/api_client.dart';

void main() {
  test('every Worker call carries the install header', () async {
    final List<Map<String, String>> seen = <Map<String, String>>[];
    final ApiClient client = ApiClient(
      baseUrl: 'https://example.test',
      client: MockClient((http.Request request) async {
        seen.add(request.headers);
        return http.Response(
          '{"data":{},"meta":{"source":"t","kind":"live","fetchedAt":"2026-12-20T00:00:00Z"}}',
          200,
        );
      }),
    );

    await client.get('/v1/health');
    await client.post('/v1/pnr', <String, dynamic>{'pnr': '1234567890'});

    expect(seen, hasLength(2));
    for (final Map<String, String> headers in seen) {
      final String? value =
          headers[kInstallHeaderName] ??
          headers[kInstallHeaderName.toLowerCase()];
      expect(value, AppConfig.installId);
    }
  });

  test('the Worker requires the same header the app sends', () {
    // A contract test: if either side renames the header, this fails.
    final String worker = File('backend/worker/src/index.ts')
        .readAsStringSync();
    expect(worker, contains(kInstallHeaderName));
    expect(kInstallHeaderName, 'X-RailPath-Install');
    expect(AppConfig.installId, isNotEmpty);
  });
}
