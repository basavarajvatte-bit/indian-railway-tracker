import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../localization/app_strings.dart';
import '../../localization/locale_registry.dart';
import '../../navigation/app_router.dart';
import '../../providers/app_providers.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings s = AppStrings.of(context);
    final Locale? current = ref.watch(localeProvider);
    final ThemeMode mode = ref.watch(themeModeProvider);

    return Scaffold(
      appBar: AppBar(title: Text(s.settings)),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: <Widget>[
          _SectionHeader(title: s.language),
          RadioListTile<String?>(
            value: null,
            groupValue: current?.languageCode,
            title: Text(s.followDevice),
            onChanged: (_) => ref.read(localeProvider.notifier).state = null,
          ),
          for (final Locale locale in LocaleRegistry.supportedLocales)
            RadioListTile<String?>(
              value: locale.languageCode,
              groupValue: current?.languageCode,
              title: Text(
                LocaleRegistry.nativeNames[locale.languageCode] ??
                    locale.languageCode,
              ),
              onChanged: (_) =>
                  ref.read(localeProvider.notifier).state = locale,
            ),
          const Divider(),
          _SectionHeader(title: s.theme),
          RadioListTile<ThemeMode>(
            value: ThemeMode.system,
            groupValue: mode,
            title: Text(s.themeSystem),
            onChanged: (ThemeMode? v) => ref
                .read(themeModeProvider.notifier)
                .state = v ?? ThemeMode.system,
          ),
          RadioListTile<ThemeMode>(
            value: ThemeMode.light,
            groupValue: mode,
            title: Text(s.themeLight),
            onChanged: (ThemeMode? v) => ref
                .read(themeModeProvider.notifier)
                .state = v ?? ThemeMode.system,
          ),
          RadioListTile<ThemeMode>(
            value: ThemeMode.dark,
            groupValue: mode,
            title: Text(s.themeDark),
            onChanged: (ThemeMode? v) => ref
                .read(themeModeProvider.notifier)
                .state = v ?? ThemeMode.system,
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: Text(s.about),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(Routes.about),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(
        title,
        style: Theme.of(context)
            .textTheme
            .labelLarge
            ?.copyWith(color: Theme.of(context).colorScheme.primary),
      ),
    );
  }
}
