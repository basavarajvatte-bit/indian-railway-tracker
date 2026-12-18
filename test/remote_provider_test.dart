import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:railpath/models/data_meta.dart';
import 'package:railpath/models/pnr_status.dart';
import 'package:railpath/models/train_status.dart';
import 'package:railpath/services/api_client.dart';
import 'package:railpath/services/rail_data_provider.dart';
import 'package:railpath/services/remote_provider.dart';

RemoteRailDataProvider providerReturning(Object body, {int status = 200}) {
  final MockClient mock = MockClient((http.Request request) async {
    return http.Response(
      body is String ? body : jsonEncode(body),
      status,
      headers: <String, String>{'content-type': 'application/json'},
    );
  });
  return RemoteRailDataProvider(
    ApiClient(client: mock, baseUrl: 'https://example.test'),
  );
}

void main() {
  test('claims live status and PNR, and nothing it cannot deliver', () {
    final RemoteRailDataProvider provider = providerReturning(
      <String, dynamic>{},
    );
    expect(provider.supports(RailCapability.liveStatus), isTrue);
    expect(provider.supports(RailCapability.pnr), isTrue);
    expect(provider.supports(RailCapability.stationBoard), isFalse);
    expect(provider.supports(RailCapability.seatAvailability), isFalse);
  });

  test(
    'maps a live response into a TrainStatus that carries its source',
    () async {
      final RemoteRailDataProvider provider = providerReturning(
        <String, dynamic>{
          'data': <String, dynamic>{
            'trainNumber': '12951',
            'trainName': 'Mumbai Rajdhani Express',
            'currentStationCode': 'UJN',
            'nextStationCode': 'MKC',
            'delayMinutes': 4,
            'progress': 0.42,
            'isLive': true,
          },
          'meta': <String, dynamic>{
            'source': 'railradar',
            'kind': 'live',
            'fetchedAt': '2026-12-19T09:41:00Z',
            'confidence': 'high',
          },
        },
      );

      final TrainStatus status = await provider.statusFor('12951');

      expect(status.trainNumber, '12951');
      expect(status.currentStationCode, 'UJN');
      expect(status.nextStationCode, 'MKC');
      expect(status.delayMinutes, 4);
      expect(status.progress, closeTo(0.42, 0.001));
      expect(status.isAvailable, isTrue);
      expect(status.isTimetableOnly, isFalse);
      expect(status.meta.source, 'railradar');
      expect(status.meta.kind, DataKind.live);
    },
  );

  test('a timetable-only response is not presented as a position', () async {
    final RemoteRailDataProvider provider = providerReturning(<String, dynamic>{
      'data': <String, dynamic>{'trainNumber': '12951', 'isLive': false},
      'meta': <String, dynamic>{
        'source': 'railradar',
        'kind': 'scheduled',
        'fetchedAt': '2026-12-19T09:41:00Z',
        'confidence': 'low',
      },
    });

    final TrainStatus status = await provider.statusFor('12951');
    expect(status.isTimetableOnly, isTrue);
    expect(status.meta.kind, DataKind.scheduled);
  });

  test('maps a PNR response without keeping any personal detail', () async {
    final RemoteRailDataProvider provider = providerReturning(<String, dynamic>{
      'data': <String, dynamic>{
        'pnr': '1234567890',
        'trainNumber': '12951',
        'trainName': 'Mumbai Rajdhani Express',
        'chartPrepared': false,
        'chartStatus': 'Chart Not Prepared',
        'passengers': <dynamic>[
          <String, dynamic>{
            'index': 1,
            'bookingStatus': 'WL/14/GN',
            'currentStatus': 'CNF',
            'coach': 'B4',
            'berth': '58 LB',
          },
        ],
      },
      'meta': <String, dynamic>{
        'source': 'railradar',
        'kind': 'live',
        'fetchedAt': '2026-12-19T09:41:00Z',
      },
    });

    final PnrStatus result = await provider.pnrFor('1234567890');

    expect(result.passengers, hasLength(1));
    expect(result.passengers.first.summary, 'CNF · B4 · 58 LB');
    expect(result.passengers.first.bookingStatus, 'WL/14/GN');
    expect(result.chartPrepared, isFalse);
    expect(result.redactedPnr, '12****');
    expect(result.toString(), isNot(contains('1234567890')));
  });
}
