import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/features/vacant_berths/capture_report.dart';

String sampleJson() => jsonEncode(<dynamic>[
      <String, dynamic>{
        'method': 'POST',
        'path': '/online-charts/api/vacantBerth',
        'qKeys': <String>[],
        'qVals': <String, String>{},
        'bKeys': <String>['trainNo', 'journeyDate', 'boardingStation'],
        'bVals': <String, String>{
          'trainNo': '12951',
          'journeyDate': '2026-12-19',
          'boardingStation': 'JAT',
        },
        'hNames': <String>['content-type', 'cookie', 'authorization'],
        'status': 200,
        'rKeys': <String>['cdd', 'error'],
        'rCounts': <String, int>{'cdd': 22},
      },
      <String, dynamic>{
        'method': 'POST',
        'path': '/online-charts/api/vacantBerth',
        'status': 200,
      },
    ]);

void main() {
  test('parses what the page recorded', () {
    final CaptureReport report = CaptureReport.parse(sampleJson());

    expect(report.requests, hasLength(2));
    final CapturedRequest first = report.requests.first;
    expect(first.method, 'POST');
    expect(first.path, '/online-charts/api/vacantBerth');
    expect(first.bodyKeys, contains('trainNo'));
    expect(first.bodyValues['trainNo'], '12951');
    expect(first.status, 200);
    expect(first.responseCounts['cdd'], 22);
  });

  test(
    'the report carries field names and counts, never values from responses',
    () {
      final String text = CaptureReport.parse(sampleJson()).toText();

      expect(
        text,
        contains('body fields: trainNo, journeyDate, boardingStation'),
      );
      expect(text, contains('trainNo=12951'));
      expect(text, contains('response counts: cdd=22'));
      // Only names of headers, never a header value.
      expect(text, contains('header names:'));
      expect(text, isNot(contains('Bearer')));
      expect(text, isNot(contains('sessionid=')));
    },
  );

  test('the same endpoint is reported once', () {
    final CaptureReport report = CaptureReport.parse(sampleJson());
    expect(report.requests, hasLength(2));
    expect(report.distinct, hasLength(1));
  });

  test('an empty capture is reported as empty, not as an error', () {
    expect(CaptureReport.parse('').isEmpty, isTrue);
    expect(CaptureReport.parse('[]').isEmpty, isTrue);
  });

  test('the double-encoded string Android returns is unwrapped', () {
    final String inner = sampleJson();
    final String outer = jsonEncode(inner);

    final CaptureReport report = CaptureReport.parse(outer);

    expect(report.requests, hasLength(2));
  });

  test('nested field names are carried, like bdd[0].bsd[0].berthNo', () {
    final String json = jsonEncode(<dynamic>[
      <String, dynamic>{
        'method': 'POST',
        'path': '/online-charts/api/vacantBerth',
        'status': 200,
        'rKeys': <String>['cdd'],
        'rCounts': <String, int>{'cdd': 22},
        'rPaths': <String>[
          'cdd',
          'cdd[0].coachName',
          'cdd[0].bdd',
          'cdd[0].bdd[0].bsd',
          'cdd[0].bdd[0].bsd[0].berthNo',
          'cdd[0].bdd[0].bsd[0].occupancy',
          'cdd[0].bdd[0].bsd[0].boardingStation',
          'cdd[0].bdd[0].bsd[0].destinationStation',
        ],
      },
    ]);

    final CaptureReport report = CaptureReport.parse(json);
    final CapturedRequest request = report.requests.single;

    expect(request.responsePaths, contains('cdd[0].bdd[0].bsd[0].berthNo'));
    expect(request.responsePaths, contains('cdd[0].bdd[0].bsd[0].occupancy'));
    expect(
      request.responsePaths,
      contains('cdd[0].bdd[0].bsd[0].boardingStation'),
    );

    final String text = report.toText();
    expect(text, contains('response field paths:'));
    expect(text, contains('cdd[0].bdd[0].bsd[0].berthNo'));
  });

  test('value sets are printed for allowlisted fields only', () {
    final String json = jsonEncode(<dynamic>[
      <String, dynamic>{
        'method': 'POST',
        'path': '/online-charts/api/coachComposition',
        'status': 200,
        'rKeys': <String>['bdd'],
        'rCounts': <String, int>{'bdd': 80},
        'rPaths': <String>[
          'bdd',
          'bdd[0].bsd',
          'bdd[0].bsd[0].berthNo',
          'bdd[0].bsd[0].occupancy',
        ],
        'rVals': <String, dynamic>{
          'bdd[0].bsd[0].berthNo': <String, int>{'1': 1, '2': 1},
          'bdd[0].bsd[0].occupancy': <String, int>{'false': 30, 'true': 50},
          'bdd[0].bsd[0].boardingStation': <String, int>{'SUR': 12},
        },
      },
    ]);

    final CaptureReport report = CaptureReport.parse(json);
    final String text = report.toText();

    expect(text, contains('value sets (allowlisted fields only):'));
    expect(text, contains('occupancy: false(30), true(50)'));
    expect(text, contains('boardingStation: SUR(12)'));
    // Personal values must never appear, whatever the page sent.
    expect(text, isNot(contains('passengerName')));
  });

  test('rubbish is ignored rather than guessed at', () {
    expect(CaptureReport.parse('not json').isEmpty, isTrue);
    expect(CaptureReport.parse('{"a":1}').isEmpty, isTrue);
  });
}
