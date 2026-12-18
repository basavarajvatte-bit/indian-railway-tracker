import 'package:flutter/material.dart';

import '../../core/config/app_config.dart';
import '../../localization/app_strings.dart';
import '../../widgets/section_card.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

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
          Text('v${AppConfig.appVersion}', style: theme.textTheme.bodySmall),
          const SizedBox(height: 20),
          SectionCard(
            title: s.disclaimer,
            child: const SizedBox.shrink(),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: s.attribution,
            child: const SizedBox.shrink(),
          ),
          const SizedBox(height: 24),
          Text(
            'This app is built to show the source and timestamp of every railway '
            'value it displays. If a value has no authorised source, it is not '
            'shown.',
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
