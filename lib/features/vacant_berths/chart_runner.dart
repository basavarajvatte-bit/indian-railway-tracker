import 'dart:async';
import 'dart:convert';

import 'package:webview_flutter/webview_flutter.dart';

import 'irctc_chart_api.dart';
import 'rate_limiter.dart';

/// One answer from the chart page.
class ChartAnswer {
  const ChartAnswer({
    required this.path,
    required this.status,
    required this.body,
    this.id = '',
    this.timedOut = false,
  });

  final String path;
  final int status;
  final String body;
  final String id;
  final bool timedOut;

  bool get isOk => status == 200 && body.trim().isNotEmpty;

  /// IRCTC refused the request. Never retried: the app backs off instead.
  bool get isBlocked => status == 403 || status == 401;

  Object? get json {
    try {
      return jsonDecode(body);
    } on FormatException {
      return null;
    }
  }
}

/// Runs one chart request at a time through the page's own session.
///
/// The page does the fetching, so its cookies and headers stay inside the page.
/// Nothing is copied out except the response body, and that is parsed with the
/// personal fields dropped.
/// Cache key for one chart read: train, origin date and boarding station.
String chartCacheKey(String train, String jDate, String boarding) =>
    '${train.trim()}|${jDate.trim()}|${boarding.trim().toUpperCase()}';

/// Field names and array counts only. Never a value.
class ChartShape {
  const ChartShape._();

  static List<String> paths(Object? json, {int maxDepth = 5}) {
    final List<String> out = <String>[];
    _walk(json, '', 0, out, maxDepth);
    return out;
  }

  static void _walk(
    Object? node,
    String prefix,
    int depth,
    List<String> out,
    int maxDepth,
  ) {
    if (depth > maxDepth || node == null) {
      return;
    }
    if (node is List<dynamic>) {
      if (node.isNotEmpty) {
        _walk(node.first, '$prefix[0]', depth + 1, out, maxDepth);
      }
      return;
    }
    if (node is! Map<String, dynamic>) {
      return;
    }
    node.forEach((String key, Object? value) {
      final String path = prefix.isEmpty ? key : '$prefix.$key';
      out.add(path);
      if (value is List<dynamic> || value is Map<String, dynamic>) {
        _walk(value, path, depth + 1, out, maxDepth);
      }
    });
  }
}

class ChartRunner {
  ChartRunner(
    this.controller, {
    ChartRateLimiter? limiter,
    Future<void> Function(String script)? jsRunner,
  })  : _limiter = limiter ?? ChartRateLimiter(),
        _jsRunner = jsRunner;

  static const String channel = 'RailPathChart';

  final WebViewController? controller;

  /// Lets a test drive the runner without a WebView. In the app this is null
  /// and the controller is used.
  final Future<void> Function(String script)? _jsRunner;
  final ChartRateLimiter _limiter;
  Completer<ChartAnswer>? _pending;
  String _currentId = '';
  int _nextId = 0;
  final Map<String, String> _idToKey = <String, String>{};
  String _currentKey = '';
  DateTime _currentStartedAt = DateTime.now();
  final List<String> log = <String>[];
  final List<ChartAnswer> answers = <ChartAnswer>[];

  /// Paths that timed out at least once, even when the retry then succeeded.
  final List<String> timeouts = <String>[];

  /// Called by the WebView when the page posts an answer.
  /// A late answer to an older request must never complete the current one.
  /// Kept as a pure function so the rule can be tested without a WebView.
  static bool acceptsAnswer(String currentId, String incomingId) =>
      currentId.isNotEmpty && currentId == incomingId;

  void onMessage(String raw) {
    final Completer<ChartAnswer>? pending = _pending;
    if (pending == null || pending.isCompleted) {
      return;
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        // Do not sit silent for 30 seconds: fail this request right away.
        log.add('unreadable answer -> 0');
        pending.complete(
          ChartAnswer(path: '?', status: 0, body: '', id: _currentId),
        );
        return;
      }
      // A late answer to an older request must never complete this one.
      final String id = decoded['id']?.toString() ?? '';
      // A late answer to an older request is still the right answer if it belongs
      // to the same coach and class, so match on that key as well as the id.
      final String? key = _idToKey[id];
      final bool sameKey = key != null && key == _currentKey;
      if (!acceptsAnswer(_currentId, id) && !sameKey) {
        log.add('late answer ignored for id $id');
        return;
      }
      final ChartAnswer answer = ChartAnswer(
        path: decoded['path']?.toString() ?? '?',
        status: (decoded['status'] as num?)?.toInt() ?? 0,
        body: decoded['body']?.toString() ?? '',
        id: id,
      );
      final double secs =
          DateTime.now().difference(_currentStartedAt).inMilliseconds / 1000;
      log.add(
          '${answer.path} -> ${answer.status} (${secs.toStringAsFixed(1)}s)');
      pending.complete(answer);
    } on FormatException {
      log.add('unreadable answer -> 0');
      pending.complete(
        ChartAnswer(path: '?', status: 0, body: '', id: _currentId),
      );
    }
  }

  /// Sends one request and waits for the page's answer.
  Future<ChartAnswer> call({
    required String path,
    required Map<String, Object?> body,
    String matchKey = '',
    Duration timeout = const Duration(seconds: 45),
  }) async {
    ChartAnswer answer = await _once(
        path: path, body: body, timeout: timeout, matchKey: matchKey);

    // One retry, and only for a timeout or a status 0. A refusal is never
    // retried.
    if ((answer.timedOut || answer.status == 0) &&
        !answer.isBlocked &&
        _limiter.mayRetry(1)) {
      log.add('retrying ${answer.path} once');
      final Duration? wait = _limiter.waitFor();
      if (wait != null && wait > Duration.zero) {
        await Future<void>.delayed(wait);
      }
      answer = await _once(
        path: path,
        body: body,
        timeout: timeout,
        matchKey: matchKey,
      );
    }
    answers.add(answer);
    return answer;
  }

  Future<ChartAnswer> _once({
    required String path,
    required Map<String, Object?> body,
    required Duration timeout,
    String matchKey = '',
  }) async {
    final Duration? wait = _limiter.waitFor();
    if (wait != null && wait > Duration.zero) {
      await Future<void>.delayed(wait);
    }
    _limiter.recordCall();
    _currentStartedAt = DateTime.now();

    _nextId++;
    _currentId = 'req$_nextId';
    _currentKey = matchKey;
    if (matchKey.isNotEmpty) {
      _idToKey[_currentId] = matchKey;
    }
    final Completer<ChartAnswer> completer = Completer<ChartAnswer>();
    _pending = completer;
    final String script = IrctcChartApi.postScript(
      path: path,
      body: body,
      channel: channel,
      requestId: _currentId,
    );
    final Future<void> Function(String) runner =
        _jsRunner ?? (String s) => controller!.runJavaScript(s);
    await runner(script);
    try {
      return await completer.future.timeout(timeout);
    } on TimeoutException {
      final double secs =
          DateTime.now().difference(_currentStartedAt).inMilliseconds / 1000;
      log.add('$path -> timeout (${secs.toStringAsFixed(1)}s)');
      if (!timeouts.contains(path)) {
        timeouts.add(path);
      }
      return ChartAnswer(
        path: path,
        status: 0,
        body: '',
        id: _currentId,
        timedOut: true,
      );
    }
  }

  /// A chart answer from the last ten minutes, if there is one.
  ChartAnswer? cached(String key) => _limiter.cached<ChartAnswer>(key);

  /// Remembers an answer for ten minutes.
  void remember(String key, ChartAnswer answer) => _limiter.store(key, answer);

  void reset() {
    log.clear();
    answers.clear();
    // A late answer from an earlier search must not be matched by coach name.
    _idToKey.clear();
    _currentKey = '';
    timeouts.clear();
    _pending = null;
    _currentId = '';
  }
}
