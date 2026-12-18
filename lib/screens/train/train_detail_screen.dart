import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/db/railpack.dart';
import '../../core/errors/app_failure.dart';
import '../../localization/app_strings.dart';
import '../../models/stop.dart';
import '../../providers/app_providers.dart';
import '../../repositories/train_repository.dart';
import '../../widgets/state_views.dart';

class TrainDetailScreen extends ConsumerWidget {
  const TrainDetailScreen({required this.trainNumber, super.key});

  final String trainNumber;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings s = AppStrings.of(context);
    final TrainRepository repository = ref.watch(trainRepositoryProvider);

    return Scaffold(
      appBar: AppBar(title: Text(trainNumber)),
      body: FutureBuilder<List<Stop>>(
        future: repository.stops(trainNumber),
        builder: (BuildContext context, AsyncSnapshot<List<Stop>> snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingView();
          }
          if (snapshot.hasError) {
            final Object error = snapshot.error!;
            return ErrorView(
              message: error is AppFailure ? error.message : s.errorGeneric,
            );
          }
          final List<Stop> stops = snapshot.data ?? const <Stop>[];
          if (stops.isEmpty) {
            return EmptyView(message: s.noResults);
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            itemCount: stops.length + 1,
            separatorBuilder: (_, int index) => index == 0
                ? const SizedBox(height: 8)
                : const Divider(height: 1),
            itemBuilder: (BuildContext context, int index) {
              if (index == 0) {
                return _Header(repository: repository);
              }
              return _StopTile(stop: stops[index - 1]);
            },
          );
        },
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.repository});

  final TrainRepository repository;

  @override
  Widget build(BuildContext context) {
    final AppStrings s = AppStrings.of(context);
    return FutureBuilder<RailPackMeta?>(
      future: repository.meta(),
      builder: (BuildContext context, AsyncSnapshot<RailPackMeta?> snapshot) {
        final RailPackMeta? meta = snapshot.data;
        if (meta == null) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                s.timetableFrom(meta.snapshotDate),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 4),
            ],
          ),
        );
      },
    );
  }
}

class _StopTile extends StatelessWidget {
  const _StopTile({required this.stop});

  final Stop stop;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final String arrival = stop.arrival ?? '--:--';
    final String departure = stop.departure ?? '--:--';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 26,
            child: Text(
              '${stop.sequence}',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  stop.stationName == null
                      ? stop.stationCode
                      : '${stop.stationCode} · ${stop.stationName}',
                  style: theme.textTheme.bodyMedium,
                ),
                if (stop.distanceKm != null)
                  Text(
                    '${stop.distanceKm} km',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(arrival, style: theme.textTheme.bodyMedium),
              Text(
                departure,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
