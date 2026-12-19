import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'chart_probe.dart';
import 'chart_vacancy_screen.dart';

/// Hidden Phase 0 screen: does IRCTC answer the read-only chart endpoints from
/// this phone, without a login?
///
/// Reachable only by tapping the version number seven times in About. It is a
/// measuring instrument, not a feature: it shows what came back and lets the
/// owner copy a redacted report.
class ChartProbeScreen extends StatefulWidget {
  const ChartProbeScreen({super.key});

  @override
  State<ChartProbeScreen> createState() => _ChartProbeScreenState();
}

class _ChartProbeScreenState extends State<ChartProbeScreen> {
  final TextEditingController _train = TextEditingController(text: '12951');
  final TextEditingController _date = TextEditingController(
    text: DateTime.now().toIso8601String().split('T').first,
  );
  ChartProbe? _probe;
  ProbeReport? _report;
  bool _running = false;

  @override
  void dispose() {
    _train.dispose();
    _date.dispose();
    _probe?.close();
    super.dispose();
  }

  Future<void> _run() async {
    final String train = _train.text.trim();
    final String date = _date.text.trim();
    if (!RegExp(r'^[0-9]{4,5}$').hasMatch(train) ||
        !RegExp(r'^[0-9]{4}-[0-9]{2}-[0-9]{2}$').hasMatch(date)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Train number and date (YYYY-MM-DD) chahiye'),
        ),
      );
      return;
    }

    setState(() {
      _running = true;
      _report = null;
      _probe = ChartProbe();
    });

    final ProbeReport report = await _probe!.run(
      trainNumber: train,
      date: date,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _report = report;
      _running = false;
    });
  }

  Future<void> _copy() async {
    final ProbeReport? report = _report;
    if (report == null) {
      return;
    }
    await Clipboard.setData(ClipboardData(text: report.toText()));
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Report copy ho gayi')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ProbeReport? report = _report;

    return Scaffold(
      appBar: AppBar(title: const Text('Chart probe (debug)')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Text(
            'Yeh screen check karti hai ki IRCTC ke chart endpoints is phone se '
            'jawab dete hain ya nahi. Koi booking, login ya captcha nahi hota.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _train,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Train number'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _date,
            decoration: const InputDecoration(
              labelText: 'Journey date (YYYY-MM-DD)',
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _running ? null : _run,
            child: Text(_running ? 'Checking...' : 'Run check'),
          ),
          if (_running)
            const Padding(
              padding: EdgeInsets.only(top: 24),
              child: LinearProgressIndicator(),
            ),
          if (report != null) ...<Widget>[
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: SelectableText(
                  report.toText(),
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontFamily: 'monospace',
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _copy,
              icon: const Icon(Icons.copy),
              label: const Text('Copy debug report'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const ChartVacancyScreen(),
                ),
              ),
              child: const Text('Vacant berths (beta)'),
            ),
            const SizedBox(height: 12),
            Text(
              report.anyOk
                  ? 'Kam se kam ek endpoint ne jawab diya. Report bhej dein.'
                  : 'Kisi endpoint ne jawab nahi diya. Report bhej dein, main '
                        'agla raasta (WebView) banaunga.',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}
