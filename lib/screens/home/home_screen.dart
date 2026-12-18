import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../localization/app_strings.dart';
import '../../navigation/app_router.dart';
import '../../providers/app_providers.dart';
import '../../services/rail_data_provider.dart';
import '../../widgets/section_card.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings s = AppStrings.of(context);
    final RailDataProvider provider = ref.watch(railDataProviderProvider);
    final bool hasLive = provider.supports(RailCapability.liveStatus);

    return Scaffold(
      appBar: AppBar(
        title: Text(s.appTitle),
        actions: <Widget>[
          IconButton(
            onPressed: () => context.push(Routes.settings),
            icon: const Icon(Icons.settings_outlined),
            tooltip: s.settings,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: <Widget>[
          Text(s.tagline, style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 16),
          if (!hasLive)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: _Notice(
                icon: Icons.info_outline,
                text: s.limitedDataNotice,
              ),
            ),
          SectionCard(
            child: ModuleTile(
              icon: Icons.search,
              label: s.searchTrain,
              onTap: () => context.push(Routes.search),
            ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: s.liveStatus,
            child: Column(
              children: <Widget>[
                ModuleTile(
                  icon: Icons.sensors,
                  label: s.liveStatus,
                  badge: hasLive ? null : s.unavailableTitle,
                  onTap: () => context.push(Routes.live),
                ),
                ModuleTile(
                  icon: Icons.confirmation_number_outlined,
                  label: s.pnrStatus,
                  badge: provider.supports(RailCapability.pnr)
                      ? null
                      : s.unavailableTitle,
                  onTap: () => context.push(Routes.pnr),
                ),
                ModuleTile(
                  icon: Icons.table_chart_outlined,
                  label: s.stationBoard,
                  badge: provider.supports(RailCapability.stationBoard)
                      ? null
                      : s.unavailableTitle,
                  onTap: () => context.push(Routes.station),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: s.recentSearches,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                s.comingSoon,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 18, color: scheme.onSecondaryContainer),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: scheme.onSecondaryContainer),
            ),
          ),
        ],
      ),
    );
  }
}
