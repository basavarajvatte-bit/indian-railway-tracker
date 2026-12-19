import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/library/favourite_train.dart';
import '../../core/library/library_state.dart';
import '../../localization/app_strings.dart';
import '../../core/stations/station_entry.dart';
import '../../navigation/app_router.dart';
import '../../providers/app_providers.dart';
import '../../providers/library_controller.dart';
import '../../services/rail_data_provider.dart';

/// Home: one card to pick From and To, two search rows, and what the user has
/// looked at before. Everything important is one tap from here.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  StationEntry? _from;
  StationEntry? _to;

  Future<void> _pick({required bool from}) async {
    final StationEntry? picked = await context.push<StationEntry>(
      Routes.stationPicker,
    );
    if (picked == null || !mounted) {
      return;
    }
    setState(() {
      if (from) {
        _from = picked;
      } else {
        _to = picked;
      }
    });
  }

  void _swap() {
    setState(() {
      final StationEntry? previousFrom = _from;
      _from = _to;
      _to = previousFrom;
    });
  }

  void _findTrains() {
    final AppStrings s = AppStrings.of(context);
    if (_from == null || _to == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(s.selectBothStations)));
      return;
    }
    context.push(
      Routes.trainsBetween(
        _from!.code,
        _to!.code,
        fromName: _from!.name,
        toName: _to!.name,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings s = AppStrings.of(context);
    final LibraryState library = ref.watch(libraryControllerProvider);
    final RailDataProvider provider = ref.watch(railDataProviderProvider);
    final bool hasLive = provider.supports(RailCapability.liveStatus);
    final bool hasPnr = provider.supports(RailCapability.pnr);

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
          _FromToCard(
            from: _from,
            to: _to,
            onPickFrom: () => _pick(from: true),
            onPickTo: () => _pick(from: false),
            onSwap: _swap,
            onFind: _findTrains,
          ),
          const SizedBox(height: 12),
          Card(
            child: InkWell(
              onTap: () => context.push(Routes.seatPlan),
              child: const Padding(
                padding: EdgeInsets.all(16),
                child: Row(
                  children: <Widget>[
                    Icon(Icons.event_seat_outlined),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Chart ke baad seat plan',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Train, From, To daalein — kahan baithna hai, kahan '
                            'khade rehna hai.',
                            style: TextStyle(fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          _SearchRow(
            icon: Icons.train_outlined,
            label: s.trainNoOrName,
            onTap: () => context.push(Routes.search),
          ),
          const SizedBox(height: 12),
          _SearchRow(
            icon: Icons.cell_tower_outlined,
            label: s.departureBoard,
            onTap: () => context.push(Routes.station),
          ),
          const SizedBox(height: 12),
          _ExploreCard(onTap: () => context.push(Routes.station)),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: _MiniTile(
                  icon: Icons.sensors,
                  label: s.liveStatus,
                  badge: hasLive ? null : s.notConnected,
                  onTap: () => context.push(Routes.live),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _MiniTile(
                  icon: Icons.confirmation_number_outlined,
                  label: s.pnrStatus,
                  badge: hasPnr ? null : s.notConnected,
                  onTap: () => context.push(Routes.pnr),
                ),
              ),
            ],
          ),
          if (library.favourites.isNotEmpty) ...<Widget>[
            const SizedBox(height: 20),
            _SectionTitle(text: s.favourites),
            for (final FavouriteTrain train in library.favourites)
              _HistoryRow(
                leading: train.number,
                title: train.name,
                onTap: () =>
                    context.push(Routes.train(train.number, name: train.name)),
              ),
          ],
          const SizedBox(height: 20),
          _SectionTitle(text: s.searchHistory),
          if (library.recentSearches.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                s.nothingHereYet,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            )
          else ...<Widget>[
            for (final String query in library.recentSearches.take(8))
              _HistoryRow(
                leading: query,
                title: '',
                onTap: () => context.push(
                  '${Routes.search}?q=${Uri.encodeComponent(query)}',
                ),
              ),
            TextButton(
              onPressed: () => ref
                  .read(libraryControllerProvider.notifier)
                  .clearRecentSearches(),
              child: Text(s.clearAll),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            s.disclaimer,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
        ],
      ),
    );
  }
}

class _FromToCard extends StatelessWidget {
  const _FromToCard({
    required this.from,
    required this.to,
    required this.onPickFrom,
    required this.onPickTo,
    required this.onSwap,
    required this.onFind,
  });

  final StationEntry? from;
  final StationEntry? to;
  final VoidCallback onPickFrom;
  final VoidCallback onPickTo;
  final VoidCallback onSwap;
  final VoidCallback onFind;

  @override
  Widget build(BuildContext context) {
    final AppStrings s = AppStrings.of(context);
    final ThemeData theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Column(
                  children: <Widget>[
                    Icon(
                      Icons.radio_button_unchecked,
                      size: 18,
                      color: theme.colorScheme.primary,
                    ),
                    Container(
                      width: 2,
                      height: 34,
                      color: theme.colorScheme.outlineVariant,
                    ),
                    Icon(
                      Icons.circle_outlined,
                      size: 18,
                      color: theme.colorScheme.error,
                    ),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    children: <Widget>[
                      _StationSlot(
                        label: s.fromStation,
                        station: from,
                        onTap: onPickFrom,
                      ),
                      const Divider(height: 18),
                      _StationSlot(
                        label: s.toStation,
                        station: to,
                        onTap: onPickTo,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: onSwap,
                  tooltip: s.swapStations,
                  icon: const Icon(Icons.swap_vert),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(onPressed: onFind, child: Text(s.findTrains)),
            ),
          ],
        ),
      ),
    );
  }
}

class _StationSlot extends StatelessWidget {
  const _StationSlot({
    required this.label,
    required this.station,
    required this.onTap,
  });

  final String label;
  final StationEntry? station;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool chosen = station != null;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        height: 44,
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                chosen ? '${station!.name} (${station!.code})' : label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: chosen
                      ? theme.colorScheme.onSurface
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            Icon(Icons.close, size: 18, color: theme.colorScheme.outline),
          ],
        ),
      ),
    );
  }
}

class _SearchRow extends StatelessWidget {
  const _SearchRow({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          child: Row(
            children: <Widget>[
              Icon(icon, size: 26, color: theme.colorScheme.primary),
              const SizedBox(width: 14),
              Expanded(child: Text(label, style: theme.textTheme.bodyLarge)),
              SizedBox(
                height: 40,
                width: 48,
                child: FilledButton(
                  onPressed: onTap,
                  style: FilledButton.styleFrom(
                    padding: EdgeInsets.zero,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Icon(Icons.search, size: 22),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ExploreCard extends StatelessWidget {
  const _ExploreCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppStrings s = AppStrings.of(context);
    final ThemeData theme = Theme.of(context);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(s.explore, style: theme.textTheme.labelMedium),
                    const SizedBox(height: 2),
                    Text(
                      s.stationSearchHint,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.explore_outlined,
                size: 40,
                color: theme.colorScheme.tertiary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text.toUpperCase(),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              letterSpacing: 0.6,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({
    required this.leading,
    required this.title,
    required this.onTap,
  });

  final String leading;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  title.isEmpty ? leading : '$leading  $title',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyLarge,
                ),
              ),
              Icon(Icons.chevron_right, color: theme.colorScheme.primary),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniTile extends StatelessWidget {
  const _MiniTile({
    required this.icon,
    required this.label,
    required this.badge,
    required this.onTap,
  });

  final IconData icon;
  final String label;

  /// Shown when the feature has no authorised source yet.
  final String? badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(icon, size: 22, color: theme.colorScheme.primary),
              const SizedBox(height: 8),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium,
              ),
              if (badge != null)
                Text(
                  badge!,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
