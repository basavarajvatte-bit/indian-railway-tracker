import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors/app_failure.dart';
import '../../localization/app_strings.dart';
import '../../models/station.dart';
import '../../providers/app_providers.dart';
import '../../widgets/provenance_badge.dart';
import '../../widgets/state_views.dart';

class StationScreen extends ConsumerStatefulWidget {
  const StationScreen({this.selectable = false, super.key});

  /// When true the screen acts as a picker: tapping a station closes it and
  /// returns that station to the caller.
  final bool selectable;

  @override
  ConsumerState<StationScreen> createState() => _StationScreenState();
}

class _StationScreenState extends ConsumerState<StationScreen> {
  final TextEditingController _controller = TextEditingController();
  Future<List<Station>>? _results;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _search(String query) {
    final String trimmed = query.trim();
    if (trimmed.isEmpty) {
      setState(() => _results = null);
      return;
    }
    setState(() {
      _results = ref.read(trainRepositoryProvider).searchStations(trimmed);
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings s = AppStrings.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.selectable ? s.selectStation : s.stationBoard),
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _controller,
              textInputAction: TextInputAction.search,
              onSubmitted: _search,
              decoration: InputDecoration(
                hintText: s.stationSearchHint,
                prefixIcon: const Icon(Icons.search),
              ),
            ),
          ),
          Expanded(child: _body(s)),
        ],
      ),
    );
  }

  Widget _body(AppStrings s) {
    if (_results == null) {
      return EmptyView(
        message: s.emptySearchHint,
        icon: Icons.location_city_outlined,
      );
    }
    return FutureBuilder<List<Station>>(
      future: _results,
      builder: (BuildContext context, AsyncSnapshot<List<Station>> snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const LoadingView();
        }
        if (snapshot.hasError) {
          final Object error = snapshot.error!;
          if (error is DataUnavailableFailure) {
            return EmptyView(
              message: s.packNotDownloaded,
              icon: Icons.download_outlined,
            );
          }
          return ErrorView(
            message: error is AppFailure ? error.message : s.errorGeneric,
            onRetry: () => _search(_controller.text),
          );
        }
        final List<Station> stations = snapshot.data ?? const <Station>[];
        if (stations.isEmpty) {
          return EmptyView(message: s.noResults);
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          itemCount: stations.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (BuildContext context, int index) {
            final Station station = stations[index];
            return Card(
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: widget.selectable
                    ? () => context.pop<Station>(station)
                    : null,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '${station.code} · ${station.name}',
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                      if (station.hasLocation)
                        Text(
                          '${station.latitude!.toStringAsFixed(3)}, '
                          '${station.longitude!.toStringAsFixed(3)}',
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      const SizedBox(height: 10),
                      ProvenanceBadge(meta: station.meta),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
