import 'package:flutter/material.dart';

import 'chart_probe.dart';
import 'irctc_web_chart_screen.dart';

/// Vacant Berths, as far as it can honestly go today.
///
/// The core logic is written and tested, but the chart data itself is not
/// connected: we do not yet know whether IRCTC answers a phone, and inventing
/// berth data is out of the question. So this screen explains the state and runs
/// the probe on demand.
class ChartVacancyScreen extends StatefulWidget {
  const ChartVacancyScreen({super.key});

  @override
  State<ChartVacancyScreen> createState() => _ChartVacancyScreenState();
}

class _ChartVacancyScreenState extends State<ChartVacancyScreen> {
  final TextEditingController _train = TextEditingController(text: '12951');
  final TextEditingController _date = TextEditingController(
    text: DateTime.now().toIso8601String().split('T').first,
  );
  ProbeReport? _report;
  bool _running = false;

  @override
  void dispose() {
    _train.dispose();
    _date.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    setState(() {
      _running = true;
      _report = null;
    });
    final ChartProbe probe = ChartProbe();
    try {
      final ProbeReport report = await probe.run(
        trainNumber: _train.text.trim(),
        date: _date.text.trim(),
      );
      if (mounted) {
        setState(() => _report = report);
      }
    } finally {
      probe.close();
      if (mounted) {
        setState(() => _running = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Vacant berths')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Chart data abhi juda nahi hai',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Gaps nikalne ka logic taiyaar aur test kiya hua hai, par '
                    'asli chart data nahi mila. Jab tak IRCTC se jawab aata hai '
                    'ya nahi yeh pata na chale, main koi berth vacant nahi '
                    'dikhaunga.',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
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
            onPressed: _running ? null : _check,
            child: Text(_running ? 'Checking...' : 'Check chart'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    IrctcWebChartScreen(trainNumber: _train.text.trim()),
              ),
            ),
            child: const Text(
              'IRCTC chart app ke andar kholein (aap login karein)',
            ),
          ),
          if (_report != null) ...<Widget>[
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: SelectableText(
                  _report!.toText(),
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontFamily: 'monospace',
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 24),
          Text(
            'Yeh app ticket book nahi karta. Vacant berth ki guarantee nahi hai; '
            'final allotment IRCTC aur TTE ke haath mein hai. Sirf official '
            'IRCTC current booking ya PRS counter se hi seat lein.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          const SelectableText('www.irctc.co.in/online-charts/'),
        ],
      ),
    );
  }
}
