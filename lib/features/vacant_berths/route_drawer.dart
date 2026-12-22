import 'package:flutter/material.dart';

import '../../core/time_format.dart';
import 'route_timeline.dart';
import 'timeline_theme.dart';

/// The time shown for a stop: arrival, or departure for the first station,
/// with the day when it is not the first one.
String routeDrawerTime(TimelineStop row) {
  final String? arrival = row.stop.arrival;
  final String? time = (arrival != null && arrival.trim().isNotEmpty)
      ? arrival
      : row.stop.departure;
  final String clock = formatClock(time);
  return row.stop.day > 1 ? '$clock · day ${row.stop.day}' : clock;
}

/// "Naam (CODE) (18 km)". The first station is 0 km; a distance that is not
/// known is left out, never guessed.
String routeDrawerTitle(
  TimelineStop row,
  int index,
  String Function(String code) label,
) {
  final int? km = row.stop.km ?? (index == 0 ? 0 : null);
  return km == null ? label(row.stop.code) : '${label(row.stop.code)} ($km km)';
}

/// A compact list of every station, one under the other, to compare against the
/// berth cards. It only reads the rows it is given.
class RouteDrawer extends StatelessWidget {
  const RouteDrawer({required this.rows, required this.label, super.key});

  final List<TimelineStop> rows;
  final String Function(String code) label;

  @override
  Widget build(BuildContext context) {
    final double width = MediaQuery.sizeOf(context).width * 0.78;
    return Drawer(
      width: width,
      backgroundColor: TimelineTheme.background,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'Poori route (${rows.length} station)',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Band karo',
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: rows.length,
                itemBuilder: (BuildContext context, int i) {
                  final TimelineStop row = rows[i];
                  return Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 7,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Padding(
                          padding: const EdgeInsets.only(top: 3, right: 8),
                          child: Icon(
                            row.isLive ? Icons.train : Icons.circle,
                            size: row.isLive ? 14 : 8,
                            color: row.vacantHere.isEmpty
                                ? TimelineTheme.grey
                                : TimelineTheme.green,
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                routeDrawerTitle(row, i, label),
                                style: const TextStyle(fontSize: 13),
                              ),
                              Text(
                                routeDrawerTime(row),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
