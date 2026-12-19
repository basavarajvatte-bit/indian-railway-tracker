import 'dart:convert';

/// One request the official IRCTC page made, with everything personal or
/// secret stripped before it is stored.
///
/// What is kept: method, path, query and body FIELD NAMES, the values of train
/// number, date and station codes only, header NAMES, response status and
/// response FIELD NAMES with array counts.
///
/// What is never kept: header values, cookies, tokens, session ids, any
/// response value.
class CapturedRequest {
  const CapturedRequest({
    required this.method,
    required this.path,
    this.queryKeys = const <String>[],
    this.queryValues = const <String, String>{},
    this.bodyKeys = const <String>[],
    this.bodyValues = const <String, String>{},
    this.headerNames = const <String>[],
    this.status,
    this.responseKeys = const <String>[],
    this.responseCounts = const <String, int>{},
    this.responsePaths = const <String>[],
    this.responseValues = const <String, Map<String, int>>{},
  });

  final String method;
  final String path;
  final List<String> queryKeys;
  final Map<String, String> queryValues;
  final List<String> bodyKeys;
  final Map<String, String> bodyValues;
  final List<String> headerNames;
  final int? status;
  final List<String> responseKeys;
  final Map<String, int> responseCounts;

  /// Field names at every level, like `cdd[0].bdd[0].bsd[0].berthNo`. Names
  /// only: no value ever reaches this list.
  final List<String> responsePaths;

  /// Distinct values with counts, for the non-personal fields only (berth
  /// number, berth type, occupied flag, boarding and destination station,
  /// berth status, class, quota). Everything else stays names-only.
  final Map<String, Map<String, int>> responseValues;

  static CapturedRequest? fromJson(Object? node) {
    if (node is! Map<String, dynamic>) {
      return null;
    }
    final Object? path = node['path'];
    final Object? method = node['method'];
    if (path is! String || path.isEmpty || method is! String) {
      return null;
    }
    return CapturedRequest(
      method: method.toUpperCase(),
      path: path,
      queryKeys: _stringList(node['qKeys']),
      queryValues: _stringMap(node['qVals']),
      bodyKeys: _stringList(node['bKeys']),
      bodyValues: _stringMap(node['bVals']),
      headerNames: _stringList(node['hNames']),
      status: (node['status'] as num?)?.toInt(),
      responseKeys: _stringList(node['rKeys']),
      responseCounts: _intMap(node['rCounts']),
      responsePaths: _stringList(node['rPaths']),
      responseValues: _valueMap(node['rVals']),
    );
  }

  static List<String> _stringList(Object? value) {
    if (value is! List<dynamic>) {
      return const <String>[];
    }
    return value.map((Object? e) => e.toString()).toList(growable: false);
  }

  static Map<String, String> _stringMap(Object? value) {
    if (value is! Map<String, dynamic>) {
      return const <String, String>{};
    }
    return value.map(
      (String key, Object? v) => MapEntry<String, String>(key, v.toString()),
    );
  }

  static Map<String, Map<String, int>> _valueMap(Object? value) {
    if (value is! Map<String, dynamic>) {
      return const <String, Map<String, int>>{};
    }
    return value.map(
      (String key, Object? bucket) => MapEntry<String, Map<String, int>>(
        key,
        bucket is Map<String, dynamic>
            ? _intMap(bucket)
            : const <String, int>{},
      ),
    );
  }

  static Map<String, int> _intMap(Object? value) {
    if (value is! Map<String, dynamic>) {
      return const <String, int>{};
    }
    return value.map(
      (String key, Object? v) =>
          MapEntry<String, int>(key, (v as num?)?.toInt() ?? 0),
    );
  }
}

class CaptureReport {
  const CaptureReport({required this.requests});

  final List<CapturedRequest> requests;

  /// Parses what the page sent back. Anything unreadable is skipped rather than
  /// guessed at.
  static CaptureReport parse(String raw) {
    if (raw.trim().isEmpty) {
      return const CaptureReport(requests: <CapturedRequest>[]);
    }
    String text = raw;
    // runJavaScriptReturningResult returns a JSON-encoded string on Android.
    if (text.startsWith('"') && text.endsWith('"')) {
      try {
        final Object? unwrapped = jsonDecode(text);
        if (unwrapped is String) {
          text = unwrapped;
        }
      } on FormatException {
        // keep the original text
      }
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(text);
    } on FormatException {
      return const CaptureReport(requests: <CapturedRequest>[]);
    }
    if (decoded is! List<dynamic>) {
      return const CaptureReport(requests: <CapturedRequest>[]);
    }
    return CaptureReport(
      requests: decoded
          .map(CapturedRequest.fromJson)
          .whereType<CapturedRequest>()
          .toList(growable: false),
    );
  }

  /// One entry per distinct method + path, so a page that calls the same
  /// endpoint five times does not produce five identical blocks.
  List<CapturedRequest> get distinct {
    final Map<String, CapturedRequest> byKey = <String, CapturedRequest>{};
    for (final CapturedRequest request in requests) {
      byKey.putIfAbsent('${request.method} ${request.path}', () => request);
    }
    return byKey.values.toList(growable: false);
  }

  bool get isEmpty => requests.isEmpty;

  /// The text the owner copies and sends back. Field names and counts only.
  String toText() {
    final StringBuffer buffer = StringBuffer()
      ..writeln('RailPath chart capture')
      ..writeln('requests seen: ${requests.length}')
      ..writeln('distinct endpoints: ${distinct.length}');
    for (final CapturedRequest request in distinct) {
      buffer.writeln('---');
      buffer.writeln('${request.method} ${request.path}');
      if (request.status != null) {
        buffer.writeln('status: ${request.status}');
      }
      if (request.queryKeys.isNotEmpty) {
        buffer.writeln('query fields: ${request.queryKeys.join(', ')}');
      }
      if (request.queryValues.isNotEmpty) {
        buffer.writeln('query values kept: ${_pairs(request.queryValues)}');
      }
      if (request.bodyKeys.isNotEmpty) {
        buffer.writeln('body fields: ${request.bodyKeys.join(', ')}');
      }
      if (request.bodyValues.isNotEmpty) {
        buffer.writeln('body values kept: ${_pairs(request.bodyValues)}');
      }
      if (request.headerNames.isNotEmpty) {
        buffer.writeln('header names: ${request.headerNames.join(', ')}');
      }
      if (request.responseKeys.isNotEmpty) {
        buffer.writeln('response fields: ${request.responseKeys.join(', ')}');
      }
      if (request.responseCounts.isNotEmpty) {
        buffer.writeln('response counts: ${_pairs(request.responseCounts)}');
      }
      if (request.responseValues.isNotEmpty) {
        buffer.writeln('value sets (allowlisted fields only):');
        request.responseValues.forEach((String path, Map<String, int> values) {
          final String pairs = values.entries
              .map((MapEntry<String, int> e) => '${e.key}(${e.value})')
              .join(', ');
          buffer.writeln('  $path: $pairs');
        });
      }
      if (request.responsePaths.isNotEmpty) {
        buffer.writeln('response field paths:');
        for (final String path in request.responsePaths.take(120)) {
          buffer.writeln('  $path');
        }
      }
    }
    return buffer.toString();
  }

  static String _pairs(Map<String, Object> values) => values.entries
      .map((MapEntry<String, Object> e) => '${e.key}=${e.value}')
      .join(', ');
}
