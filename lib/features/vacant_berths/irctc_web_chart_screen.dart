import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'capture_report.dart';
import 'capture_script.dart';
import 'chart_payload.dart';
import 'irctc_allowlist.dart';
import 'models.dart';

/// Strategy B for the chart feature.
///
/// IRCTC answers a direct request from the app with 403, so the app cannot read
/// the chart on its own. Here the user opens the official charts page inside the
/// app, signs in or solves any captcha THEMSELVES, and the app then asks that
/// page for the same read-only chart data, using the page's own session.
///
/// What this screen never does: read the password, fill a login form, solve or
/// bypass a captcha, or send anything to our own servers.
class IrctcWebChartScreen extends StatefulWidget {
  const IrctcWebChartScreen({required this.trainNumber, super.key});

  final String trainNumber;

  @override
  State<IrctcWebChartScreen> createState() => _IrctcWebChartScreenState();
}

class _IrctcWebChartScreenState extends State<IrctcWebChartScreen> {
  late final WebViewController _controller;
  String _status = 'IRCTC ka charts page khul raha hai...';
  bool _reading = false;
  ChartPayload? _payload;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel(
        'RailPath',
        onMessageReceived: (JavaScriptMessage message) =>
            _onPageData(message.message),
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          // Only IRCTC may be opened in this WebView.
          onNavigationRequest: (NavigationRequest request) =>
              IrctcAllowlist.mayNavigate(request.url)
                  ? NavigationDecision.navigate
                  : NavigationDecision.prevent,
          onPageFinished: (String url) async {
            // Install the recorder on every page, so whatever the page itself
            // sends is captured in redacted form.
            try {
              await _controller.runJavaScript(CaptureScript.source);
            } on Exception {
              // A page that refuses the script simply captures nothing.
            }
            if (mounted && !_reading) {
              setState(
                () => _status =
                    'Page khul gaya. Login ya captcha aap khud karein, phir '
                        '"Read chart" dabayein.',
              );
            }
          },
        ),
      )
      ..loadRequest(Uri.parse('https://www.irctc.co.in/online-charts/'));
  }

  Future<void> _readChart() async {
    setState(() {
      _reading = true;
      _status = 'Chart padha ja raha hai...';
      _payload = null;
    });

    final String train = widget.trainNumber;
    final String script = '''
      (async function () {
        const paths = [
          '/bin/trainComposition?trainNo=$train',
          '/bin/coachComposition?trainNo=$train',
          '/bin/vacantBerth?trainNo=$train'
        ];
        const out = [];
        for (const p of paths) {
          try {
            const r = await fetch(p, {credentials: 'include',
              headers: {'accept': 'application/json, text/plain, */*'}});
            const t = await r.text();
            out.push({p: p, s: r.status, b: t.slice(0, 400000)});
          } catch (e) {
            out.push({p: p, s: 0, b: ''});
          }
        }
        RailPath.postMessage(JSON.stringify(out));
      })();
    ''';

    try {
      await _controller.runJavaScript(script);
    } on Exception catch (error) {
      if (mounted) {
        setState(() {
          _reading = false;
          _status = 'Page se baat nahi ho payi (${error.runtimeType}).';
        });
      }
    }
  }

  void _onPageData(String raw) {
    if (!mounted) {
      return;
    }
    final List<ChartBerthRecord> records = <ChartBerthRecord>[];
    final Set<String> dropped = <String>{};
    final List<String> answers = <String>[];

    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is List<dynamic>) {
        for (final Object? entry in decoded) {
          if (entry is! Map<String, dynamic>) {
            continue;
          }
          final String path = entry['p']?.toString() ?? '?';
          final int status = (entry['s'] as num?)?.toInt() ?? 0;
          final String body = entry['b']?.toString() ?? '';
          answers.add('$path -> $status');
          if (status == 200 && body.isNotEmpty) {
            try {
              final ChartPayload payload = ChartPayload.parse(body);
              records.addAll(payload.records);
              dropped.addAll(payload.droppedPersonalFields);
            } on ChartPayloadError {
              answers.add('$path -> not JSON');
            }
          }
        }
      }
    } on FormatException {
      answers.add('page sent something unreadable');
    }

    final int vacant = records
        .where((ChartBerthRecord r) => r.occupancy == Occupancy.vacant)
        .length;

    setState(() {
      _reading = false;
      _payload = ChartPayload(
        records: records,
        droppedPersonalFields: dropped.toList(growable: false)..sort(),
      );
      _status = records.isEmpty
          ? 'Chart se berth records nahi mile.\n${answers.join('\n')}'
          : '${records.length} berth records mile, unme $vacant vacant.';
    });
  }

  /// Reads what the page recorded and copies it, so the owner can send it back.
  Future<void> _copyCapture() async {
    String raw = '';
    try {
      final Object result = await _controller.runJavaScriptReturningResult(
        'JSON.stringify(window.__railpathCapture || [])',
      );
      raw = result.toString();
    } on Exception {
      raw = '';
    }
    final CaptureReport report = CaptureReport.parse(raw);
    if (!mounted) {
      return;
    }
    if (report.isEmpty) {
      setState(
        () => _status =
            'Kuch capture nahi hua. Page pe train search khud karein, phir dobara '
                'Copy capture report dabayein.',
      );
      return;
    }
    await Clipboard.setData(ClipboardData(text: report.toText()));
    if (mounted) {
      setState(
        () => _status =
            '${report.distinct.length} endpoint capture hue. Report copy ho gayi — '
                'mujhe bhej dein.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ChartPayload payload = _payload ??
        const ChartPayload(
          records: <ChartBerthRecord>[],
          droppedPersonalFields: <String>[],
        );

    return Scaffold(
      appBar: AppBar(
        title: Text('Chart: ${widget.trainNumber}'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Copy capture report',
            onPressed: _copyCapture,
            icon: const Icon(Icons.copy_all_outlined),
          ),
          IconButton(
            tooltip: 'Read chart',
            onPressed: _reading ? null : _readChart,
            icon: const Icon(Icons.download_for_offline_outlined),
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          Container(
            width: double.infinity,
            color: theme.colorScheme.surfaceContainerHighest,
            padding: const EdgeInsets.all(12),
            child: Text(_status, style: theme.textTheme.bodySmall),
          ),
          if (payload.droppedPersonalFields.isNotEmpty)
            Container(
              width: double.infinity,
              color: theme.colorScheme.secondaryContainer,
              padding: const EdgeInsets.all(10),
              child: Text(
                'Personal fields hata diye: ${payload.droppedPersonalFields.join(', ')}',
                style: theme.textTheme.labelSmall,
              ),
            ),
          Expanded(child: WebViewWidget(controller: _controller)),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Text(
                'Yeh app ticket book nahi karta aur berth ki guarantee nahi deta. '
                'Berth tabhi use karein jab uska valid ticket ho ya TTE ne diya ho.',
                style: theme.textTheme.labelSmall,
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
