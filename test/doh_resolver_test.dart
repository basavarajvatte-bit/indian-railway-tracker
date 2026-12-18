import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:railpath/core/net/doh_resolver.dart';

void main() {
  test('reads the A record from a DNS-over-HTTPS answer', () async {
    final MockClient mock = MockClient((http.Request request) async {
      expect(request.url.host, 'cloudflare-dns.com');
      return http.Response(
        jsonEncode(<String, dynamic>{
          'Status': 0,
          'Answer': <dynamic>[
            <String, dynamic>{
              'name': 'example.test',
              'type': 1,
              'TTL': 300,
              'data': '104.21.90.28',
            },
          ],
        }),
        200,
      );
    });

    final DohResult result = await DohResolver.resolve(
      'example.test',
      client: mock,
    );

    expect(result.ok, isTrue);
    expect(result.address, '104.21.90.28');
    expect(result.endpoint, contains('cloudflare-dns.com'));
  });

  test('skips a CNAME and takes the A record', () async {
    final MockClient mock = MockClient((http.Request request) async {
      return http.Response(
        jsonEncode(<String, dynamic>{
          'Answer': <dynamic>[
            <String, dynamic>{
              'name': 'example.test',
              'type': 5,
              'data': 'alias.test',
            },
            <String, dynamic>{
              'name': 'alias.test',
              'type': 1,
              'TTL': 60,
              'data': '1.2.3.4',
            },
          ],
        }),
        200,
      );
    });

    final DohResult result = await DohResolver.resolve(
      'alias-check.test',
      client: mock,
    );
    expect(result.address, '1.2.3.4');
  });

  test('falls through to the next endpoint when the first fails', () async {
    int calls = 0;
    final MockClient mock = MockClient((http.Request request) async {
      calls++;
      if (calls == 1) {
        return http.Response('nope', 500);
      }
      return http.Response(
        jsonEncode(<String, dynamic>{
          'Answer': <dynamic>[
            <String, dynamic>{'type': 1, 'TTL': 60, 'data': '172.67.193.195'},
          ],
        }),
        200,
      );
    });

    final DohResult result = await DohResolver.resolve(
      'second-endpoint.test',
      client: mock,
    );

    expect(calls, greaterThan(1));
    expect(result.address, '172.67.193.195');
    expect(result.endpoint, contains('dns.google'));
  });

  test('reports failure instead of inventing an address', () async {
    final MockClient mock = MockClient((http.Request request) async {
      return http.Response(
        jsonEncode(<String, dynamic>{'Status': 3, 'Answer': <dynamic>[]}),
        200,
      );
    });

    final DohResult result = await DohResolver.resolve(
      'missing.test',
      client: mock,
    );

    expect(result.ok, isFalse);
    expect(result.address, isNull);
    expect(result.error, isNotNull);
  });

  test('a bad body does not throw out of resolve', () async {
    final MockClient mock = MockClient((http.Request request) async {
      return http.Response('<html>blocked</html>', 200);
    });

    final DohResult result = await DohResolver.resolve(
      'garbage.test',
      client: mock,
    );
    expect(result.ok, isFalse);
  });
}
