import 'package:flutter/material.dart';

import '../../core/time_format.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/db/railpack.dart';
import '../../core/library/favourite_train.dart';
import '../../core/library/library_state.dart';
import '../../core/errors/app_failure.dart';
import '../../localization/app_strings.dart';
import '../../models/stop.dart';
import '../../providers/app_providers.dart';
import '../../providers/library_controller.dart';
import '../../providers/settings_controller.dart';
import '../../repositories/train_repository.dart';
import '../../services/notification_service.dart';
import '../../services/reminder_planner.dart';
import '../../widgets/state_views.dart';

class TrainDetailScreen extends ConsumerStatefulWidget {
  const TrainDetailScreen({
    required this.trainNumber,
    this.trainName,
    super.key,
  });

  final String trainNumber;

  /// Carried through from the search result so a favourite can be named.
  final String? trainName;

  @override
  ConsumerState<TrainDetailScreen> createState() => _TrainDetailScreenState();
}

class _TrainDetailScreenState extends ConsumerState<TrainDetailScreen> {
  late Future<List<Stop>> _stops;

  @override
  void initState() {
    super.initState();
    _stops = ref.read(trainRepositoryProvider).stops(widget.trainNumber);
  }

  Future<void> _remind(List<Stop> stops) async {
    final AppStrings s = AppStrings.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final NotificationService notifications = ref.read(
      notificationServiceProvider,
    );
    final int lead = ref.read(settingsControllerProvider).reminderLeadMinutes;

    if (stops.isEmpty) {
      return;
    }
    final Stop first = stops.first;
    final DateTime now = DateTime.now();
    DateTime journeyDate = DateTime(now.year, now.month, now.day);
    DateTime? departure = ReminderPlanner.departureMoment(
      departureTime: first.departure,
      journeyDate: journeyDate,
    );
    if (departure == null) {
      messenger.showSnackBar(SnackBar(content: Text(s.reminderTooLate)));
      return;
    }
    if (departure.isBefore(now)) {
      journeyDate = journeyDate.add(const Duration(days: 1));
      departure = ReminderPlanner.departureMoment(
        departureTime: first.departure,
        journeyDate: journeyDate,
      );
    }
    if (departure == null) {
      messenger.showSnackBar(SnackBar(content: Text(s.reminderTooLate)));
      return;
    }

    final DateTime? remindAt = ReminderPlanner.reminderTime(
      departure: departure,
      leadMinutes: lead,
      now: now,
    );
    if (remindAt == null) {
      messenger.showSnackBar(SnackBar(content: Text(s.reminderTooLate)));
      return;
    }

    final bool granted = await notifications.requestPermission();
    if (!granted) {
      messenger.showSnackBar(
        SnackBar(content: Text(s.reminderPermissionDenied)),
      );
      return;
    }

    await notifications.schedule(
      id: widget.trainNumber.hashCode & 0x7fffffff,
      title: '${widget.trainNumber} ${first.stationCode}',
      body:
          '${formatClock(first.departure)} · ${first.stationName ?? first.stationCode}',
      at: remindAt,
    );

    if (!mounted) {
      return;
    }
    final String hh = remindAt.hour.toString().padLeft(2, '0');
    final String mm = remindAt.minute.toString().padLeft(2, '0');
    messenger.showSnackBar(
      SnackBar(content: Text(s.reminderSetAt(formatClock('$hh:$mm')))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings s = AppStrings.of(context);
    final TrainRepository repository = ref.watch(trainRepositoryProvider);
    final LibraryState library = ref.watch(libraryControllerProvider);
    final bool isFavourite = library.isFavourite(widget.trainNumber);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.trainName ?? widget.trainNumber),
        actions: <Widget>[
          IconButton(
            tooltip: isFavourite ? s.removeFromFavourites : s.addToFavourites,
            icon: Icon(isFavourite ? Icons.star : Icons.star_border),
            onPressed: () => ref
                .read(libraryControllerProvider.notifier)
                .toggleFavourite(
                  FavouriteTrain(
                    number: widget.trainNumber,
                    name: widget.trainName ?? widget.trainNumber,
                  ),
                ),
          ),
        ],
      ),
      body: FutureBuilder<List<Stop>>(
        future: _stops,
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
          return Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: FutureBuilder<RailPackMeta?>(
                        future: repository.meta(),
                        builder:
                            (
                              BuildContext context,
                              AsyncSnapshot<RailPackMeta?> meta,
                            ) {
                              if (meta.data == null) {
                                return const SizedBox.shrink();
                              }
                              return Text(
                                s.timetableFrom(meta.data!.snapshotDate),
                                style: Theme.of(context).textTheme.bodySmall,
                              );
                            },
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => _remind(stops),
                      icon: const Icon(
                        Icons.notifications_active_outlined,
                        size: 18,
                      ),
                      label: Text(s.remindMe),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  itemCount: stops.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (BuildContext context, int index) {
                    return _StopTile(stop: stops[index]);
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _StopTile extends StatelessWidget {
  const _StopTile({required this.stop});

  final Stop stop;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final String arrival = formatClock(stop.arrival);
    final String departure = formatClock(stop.departure);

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
