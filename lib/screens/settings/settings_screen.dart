import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/settings/app_settings.dart';
import '../../localization/app_strings.dart';
import '../../localization/locale_registry.dart';
import '../../navigation/app_router.dart';
import '../../providers/settings_controller.dart';
import '../../services/reminder_planner.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings s = AppStrings.of(context);
    final AppSettings settings = ref.watch(settingsControllerProvider);
    final SettingsController controller = ref.read(
      settingsControllerProvider.notifier,
    );

    return Scaffold(
      appBar: AppBar(title: Text(s.settings)),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: <Widget>[
          _SectionHeader(title: s.language),
          RadioListTile<String?>(
            value: null,
            groupValue: settings.languageCode,
            title: Text(s.followDevice),
            onChanged: (_) => controller.setLanguage(null),
          ),
          for (final Locale locale in LocaleRegistry.supportedLocales)
            RadioListTile<String?>(
              value: locale.languageCode,
              groupValue: settings.languageCode,
              title: Text(
                LocaleRegistry.nativeNames[locale.languageCode] ??
                    locale.languageCode,
              ),
              onChanged: (_) => controller.setLanguage(locale),
            ),
          const Divider(),
          _SectionHeader(title: s.theme),
          for (final ThemeMode mode in ThemeMode.values)
            RadioListTile<ThemeMode>(
              value: mode,
              groupValue: settings.themeMode,
              title: Text(_themeLabel(s, mode)),
              onChanged: (ThemeMode? value) {
                if (value != null) {
                  controller.setThemeMode(value);
                }
              },
            ),
          const Divider(),
          _SectionHeader(title: s.reminderLeadTime),
          for (final int minutes in ReminderPlanner.leadMinutesOptions)
            RadioListTile<int>(
              value: minutes,
              groupValue: settings.reminderLeadMinutes,
              title: Text(s.minutesBefore(minutes)),
              onChanged: (int? value) {
                if (value != null) {
                  controller.setReminderLeadMinutes(value);
                }
              },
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

  static String _themeLabel(AppStrings s, ThemeMode mode) => switch (mode) {
        ThemeMode.system => s.themeSystem,
        ThemeMode.light => s.themeLight,
        ThemeMode.dark => s.themeDark,
      };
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
