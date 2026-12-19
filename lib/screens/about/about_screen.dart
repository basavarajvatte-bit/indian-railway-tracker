import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_config.dart';
import '../../localization/app_strings.dart';
import '../../providers/app_providers.dart';
import '../../widgets/section_card.dart';
import '../../features/vacant_berths/chart_probe_screen.dart';

class AboutScreen extends ConsumerStatefulWidget {
  const AboutScreen({super.key});

  @override
  ConsumerState<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends ConsumerState<AboutScreen> {
  bool _running = false;
  String? _report;
  int _versionTaps = 0;

  Future<void> _runCheck() async {
    setState(() {
      _running = true;
      _report = null;
    });
    final String report = await ref.read(apiClientProvider).diagnose();
    if (!mounted) {
      return;
    }
    setState(() {
      _report = report;
      _running = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings s = AppStrings.of(context);
    final ThemeData theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(s.about)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Text(s.appTitle, style: theme.textTheme.headlineSmall),
          const SizedBox(height: 4),
          // Hidden Phase 0 probe: seven taps on the version number.
          GestureDetector(
            onTap: () {
              _versionTaps++;
              if (_versionTaps >= 7) {
                _versionTaps = 0;
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const ChartProbeScreen(),
                  ),
                );
              }
            },
            child: Text(
              'v${AppConfig.appVersion}',
              style: theme.textTheme.bodySmall,
            ),
          ),
          const SizedBox(height: 20),
          SectionCard(
            title: s.connectionCheck,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(s.connectionCheckHint, style: theme.textTheme.bodySmall),
                const SizedBox(height: 10),
                FilledButton.tonal(
                  onPressed: _running ? null : _runCheck,
                  child: Text(_running ? s.checking : s.runCheck),
                ),
                if (_report != null) ...<Widget>[
                  const SizedBox(height: 12),
                  SelectableText(
                    _report!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontFamily: 'monospace',
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          SectionCard(title: s.disclaimer, child: const SizedBox.shrink()),
          const SizedBox(height: 12),
          SectionCard(title: s.attribution, child: const SizedBox.shrink()),
          const SizedBox(height: 24),
          Text(
            'Every railway value in this app carries its source and timestamp. '
            'If a value has no authorised source, it is not shown.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
