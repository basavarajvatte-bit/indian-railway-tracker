import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'irctc_allowlist.dart';

/// What one attempt at an IRCTC chart endpoint produced.
class ProbeResult {
  const ProbeResult({
    required this.path,
    this.statusCode,
    this.fieldNames = const <String>[],
    this.recordCount,
    this.error,
    this.rejected,
    this.isJson = false,
  });

  final String path;
  final int? statusCode;

  /// Field names only. Never values, never cookies, never tokens.
  final List<String> fieldNames;
  final int? recordCount;
  final String? error;

  /// Set when our own allowlist refused the request before it was sent.
  final String? rejected;

  /// True only when the body parsed as JSON. An HTML captcha or login page can
  /// arrive with a 200, and that is not an answer.
  final bool isJson;

  bool get reached => statusCode != null;
  bool get ok => reached && statusCode! >= 200 && statusCode! < 300 && isJson;
}

class ProbeReport {
  const ProbeReport({
    required this.trainNumber,
    required this.date,
    required this.results,
    required this.ranAt,
  });

  final String trainNumber;
  final String date;
  final List<ProbeResult> results;
  final DateTime ranAt;

  bool get anyOk => results.any((ProbeResult r) => r.ok);

  /// Plain text a user can copy and paste back to the developer.
  ///
  /// Redacted on purpose: no cookies, no headers, no request body, no response
  /// values. Only what is needed to decide whether the endpoints answer at all.
  String toText() {
    final StringBuffer buffer = StringBuffer()
      ..writeln('RailPath chart probe')
      ..writeln('train: $trainNumber')
      ..writeln('date: $date')
      ..writeln('ran: ${ranAt.toUtc().toIso8601String()}')
      ..writeln(
        'verdict: ${anyOk ? 'at least one endpoint answered' : 'no endpoint answered'}',
      );
    for (final ProbeResult result in results) {
      buffer.writeln('---');
      buffer.writeln('path: ${result.path}');
      if (result.rejected != null) {
        buffer.writeln('refused by allowlist: ${result.rejected}');
        continue;
      }
      buffer.writeln('status: ${result.statusCode ?? 'no response'}');
      buffer.writeln('json: ${result.isJson ? 'yes' : 'no'}');
      if (result.error != null) {
        buffer.writeln('error: ${result.error}');
      }
      if (result.recordCount != null) {
        buffer.writeln('records: ${result.recordCount}');
      }
      if (result.fieldNames.isNotEmpty) {
        buffer.writeln('fields: ${result.fieldNames.take(40).join(', ')}');
      }
    }
    return buffer.toString();
  }
}

/// Phase 0 feasibility check: does IRCTC answer these read-only endpoints from a
/// phone, without a login?
///
/// This class only reports what happened. It never guesses, never retries more
/// than once, and never treats a failure as success.
class ChartProbe {
  ChartProbe({http.Client? client, this.timeout = const Duration(seconds: 20)})
    : _client = client ?? http.Client();

  final http.Client _client;
  final Duration timeout;

  static const String host = 'www.irctc.co.in';

  List<String> endpointsFor(String trainNumber, String date) => <String>[
    '/online-charts/api/trainComposition?trainNo=$trainNumber',
    '/online-charts/api/coachComposition?trainNo=$trainNumber',
    '/online-charts/api/vacantBerth?trainNo=$trainNumber&journeyDate=$date',
  ];

  Future<ProbeReport> run({
    required String trainNumber,
    required String date,
  }) async {
    final List<ProbeResult> results = <ProbeResult>[];
    for (final String path in endpointsFor(trainNumber, date)) {
      results.add(await _probeOne(path));
    }
    return ProbeReport(
      trainNumber: trainNumber,
      date: date,
      results: results,
      ranAt: DateTime.now(),
    );
  }

  Future<ProbeResult> _probeOne(String path) async {
    final Uri uri = Uri.parse('https://$host$path');

    // Our own guard runs first: nothing outside the chart paths leaves the app.
    final String? rejection = IrctcAllowlist.rejectionReason(uri);
    if (rejection != null) {
      return ProbeResult(path: path, rejected: rejection);
    }

    for (int attempt = 1; attempt <= 2; attempt++) {
      try {
        final http.Response response = await _client
            .get(
              uri,
              headers: const <String, String>{
                'accept': 'application/json, text/plain, */*',
              },
            )
            .timeout(timeout);

        final _Shape shape = _readShape(response.body);
        return ProbeResult(
          path: path,
          statusCode: response.statusCode,
          fieldNames: shape.fields,
          recordCount: shape.count,
          isJson: shape.isJson,
        );
      } on TimeoutException {
        if (attempt == 2) {
          return ProbeResult(path: path, error: 'timeout');
        }
      } on Exception catch (error) {
        // The type only: a message can contain a URL with a session token.
        if (attempt == 2) {
          return ProbeResult(path: path, error: error.runtimeType.toString());
        }
      }
    }
    return ProbeResult(path: path, error: 'gave up');
  }

  /// Field names and a record count from whatever came back, and nothing else.
  static _Shape _readShape(String body) {
    if (body.isEmpty) {
      return const _Shape(<String>[], null, false);
    }
    try {
      final Object? decoded = jsonDecode(body);
      return _Shape(_fieldNames(decoded), _count(decoded), true);
    } on FormatException {
      // Not JSON: probably an HTML login or captcha page. Say so, keep nothing.
      final String lower = body.toLowerCase();
      if (lower.contains('captcha')) {
        return const _Shape(<String>['(html: captcha)'], null, false);
      }
      if (lower.contains('login') || lower.contains('sign in')) {
        return const _Shape(<String>['(html: login page)'], null, false);
      }
      return const _Shape(<String>['(html)'], null, false);
    }
  }

  static List<String> _fieldNames(Object? value, {int depth = 0}) {
    if (depth > 3) {
      return const <String>[];
    }
    final Set<String> names = <String>{};
    if (value is Map<String, dynamic>) {
      for (final MapEntry<String, dynamic> entry in value.entries) {
        names.add(entry.key);
        names.addAll(_fieldNames(entry.value, depth: depth + 1));
      }
    } else if (value is List<dynamic> && value.isNotEmpty) {
      names.addAll(_fieldNames(value.first, depth: depth + 1));
    }
    return names.toList(growable: false);
  }

  static int? _count(Object? value) {
    if (value is List<dynamic>) {
      return value.length;
    }
    if (value is Map<String, dynamic>) {
      for (final Object? entry in value.values) {
        if (entry is List<dynamic>) {
          return entry.length;
        }
      }
    }
    return null;
  }

  void close() => _client.close();
}

class _Shape {
  const _Shape(this.fields, this.count, this.isJson);

  final List<String> fields;
  final int? count;
  final bool isJson;
}
