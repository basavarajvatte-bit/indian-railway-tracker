import 'dart:async';
import 'dart:convert';

import 'package:webview_flutter/webview_flutter.dart';

import 'irctc_chart_api.dart';

/// One answer from the chart page.
class ChartAnswer {
  const ChartAnswer({
    required this.path,
    required this.status,
    required this.body,
  });

  final String path;
  final int status;
  final String body;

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
  ChartRunner(this.controller);

  static const String channel = 'RailPathChart';

  final WebViewController controller;
  Completer<ChartAnswer>? _pending;
  final List<String> log = <String>[];

  /// Called by the WebView when the page posts an answer.
  void onMessage(String raw) {
    final Completer<ChartAnswer>? pending = _pending;
    if (pending == null || pending.isCompleted) {
      return;
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        pending.complete(const ChartAnswer(path: '?', status: 0, body: ''));
        return;
      }
      final ChartAnswer answer = ChartAnswer(
        path: decoded['path']?.toString() ?? '?',
        status: (decoded['status'] as num?)?.toInt() ?? 0,
        body: decoded['body']?.toString() ?? '',
      );
      log.add('${answer.path} -> ${answer.status}');
      pending.complete(answer);
    } on FormatException {
      pending.complete(const ChartAnswer(path: '?', status: 0, body: ''));
    }
  }

  /// Sends one request and waits for the page's answer.
  Future<ChartAnswer> call({
    required String path,
    required Map<String, Object?> body,
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final Completer<ChartAnswer> completer = Completer<ChartAnswer>();
    _pending = completer;
    await controller.runJavaScript(
      IrctcChartApi.postScript(path: path, body: body, channel: channel),
    );
    try {
      return await completer.future.timeout(timeout);
    } on TimeoutException {
      log.add('$path -> timeout');
      return ChartAnswer(path: path, status: 0, body: '');
    }
  }

  void reset() {
    log.clear();
    _pending = null;
  }
}
