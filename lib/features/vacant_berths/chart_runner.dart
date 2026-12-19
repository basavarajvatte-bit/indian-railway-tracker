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
class ChartRunner {
  ChartRunner(this.controller, {ChartRateLimiter? limiter})
      : _limiter = limiter ?? ChartRateLimiter();

  static const String channel = 'RailPathChart';

  final WebViewController controller;
  final ChartRateLimiter _limiter;
  Completer<ChartAnswer>? _pending;
  String _currentId = '';
  int _nextId = 0;
  final List<String> log = <String>[];
  final List<ChartAnswer> answers = <ChartAnswer>[];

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
        return;
      }
      // A late answer to an older request must never complete this one.
      final String id = decoded['id']?.toString() ?? '';
      if (!acceptsAnswer(_currentId, id)) {
        log.add('late answer ignored for id $id');
        return;
      }
      final ChartAnswer answer = ChartAnswer(
        path: decoded['path']?.toString() ?? '?',
        status: (decoded['status'] as num?)?.toInt() ?? 0,
        body: decoded['body']?.toString() ?? '',
        id: id,
      );
      log.add('${answer.path} -> ${answer.status}');
      pending.complete(answer);
    } on FormatException {
      return;
    }
  }

  /// Sends one request and waits for the page's answer.
  Future<ChartAnswer> call({
    required String path,
    required Map<String, Object?> body,
    Duration timeout = const Duration(seconds: 30),
  }) async {
    ChartAnswer answer = await _once(path: path, body: body, timeout: timeout);

    // One retry, and only for a timeout or a status 0. Never a third attempt.
    if ((answer.timedOut || answer.status == 0) && _limiter.mayRetry(1)) {
      log.add('retrying ${answer.path} once');
      final Duration? wait = _limiter.waitFor();
      if (wait != null && wait > Duration.zero) {
        await Future<void>.delayed(wait);
      }
      answer = await _once(path: path, body: body, timeout: timeout);
    }
    answers.add(answer);
    return answer;
  }

  Future<ChartAnswer> _once({
    required String path,
    required Map<String, Object?> body,
    required Duration timeout,
  }) async {
    final Duration? wait = _limiter.waitFor();
    if (wait != null && wait > Duration.zero) {
      await Future<void>.delayed(wait);
    }
    _limiter.recordCall();

    _nextId++;
    _currentId = 'req$_nextId';
    final Completer<ChartAnswer> completer = Completer<ChartAnswer>();
    _pending = completer;
    await controller.runJavaScript(
      IrctcChartApi.postScript(
        path: path,
        body: body,
        channel: channel,
        requestId: _currentId,
      ),
    );
    try {
      return await completer.future.timeout(timeout);
    } on TimeoutException {
      log.add('$path -> timeout');
      return ChartAnswer(
        path: path,
        status: 0,
        body: '',
        id: _currentId,
        timedOut: true,
      );
    }
  }

  void reset() {
    log.clear();
    answers.clear();
    _pending = null;
    _currentId = '';
  }
}
