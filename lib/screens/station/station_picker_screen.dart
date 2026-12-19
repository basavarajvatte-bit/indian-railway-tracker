import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/stations/station_directory.dart';
import '../../core/stations/station_entry.dart';
import '../../localization/app_strings.dart';
import '../../providers/station_directory_provider.dart';

/// Type a city, see all of its stations. Type a code, get that station first.
///
/// Everything here runs on the device from `assets/data/stations.json`.
class StationPickerScreen extends ConsumerStatefulWidget {
  const StationPickerScreen({this.title, super.key});

  final String? title;

  @override
  ConsumerState<StationPickerScreen> createState() =>
      _StationPickerScreenState();
}

class _StationPickerScreenState extends ConsumerState<StationPickerScreen> {
  final TextEditingController _controller = TextEditingController();
  Timer? _debounce;
  String _query = '';

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    // 80 ms is enough to feel instant and cheap enough for a low-end phone.
    _debounce = Timer(const Duration(milliseconds: 80), () {
      if (mounted) {
        setState(() => _query = value);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings s = AppStrings.of(context);
    final AsyncValue<StationDirectory> directory = ref.watch(
      stationDirectoryProvider,
    );

    return Scaffold(
      appBar: AppBar(title: Text(widget.title ?? s.selectStation)),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: TextField(
              controller: _controller,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onChanged: _onChanged,
              decoration: InputDecoration(
                hintText: s.stationSearchHint,
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _controller.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          _controller.clear();
                          setState(() => _query = '');
                        },
                      ),
              ),
            ),
          ),
          Expanded(
            child: directory.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (Object error, StackTrace stack) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(s.errorGeneric, textAlign: TextAlign.center),
                ),
              ),
              data: (StationDirectory data) => _results(s, data),
            ),
          ),
        ],
      ),
    );
  }

  Widget _results(AppStrings s, StationDirectory directory) {
    final String query = _query.trim();
    final List<StationEntry> rows = query.isEmpty
        ? directory.search('a', limit: 12)
        : directory.search(query);

    if (rows.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(
              Icons.search_off,
              size: 40,
              color: Theme.of(context).colorScheme.outline,
            ),
            const SizedBox(height: 12),
            Text(s.noStationFound, textAlign: TextAlign.center),
            if (query.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                s.checkSpellingOrCode,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ],
        ),
      );
    }

    return ListView.separated(
      itemCount: rows.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (BuildContext context, int index) {
        final StationEntry station = rows[index];
        return _StationRow(
          station: station,
          query: query,
          onTap: () => context.pop<StationEntry>(station),
        );
      },
    );
  }
}

class _StationRow extends StatelessWidget {
  const _StationRow({
    required this.station,
    required this.query,
    required this.onTap,
  });

  final StationEntry station;
  final String query;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final String name = station.name;
    final String subtitle = <String>[
      if (station.city.isNotEmpty) station.city,
      if (station.state != null && station.state!.isNotEmpty) station.state!,
    ].join(', ');

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: <Widget>[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: theme.colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                station.code,
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onPrimaryContainer,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  _HighlightedName(name: name, query: query),
                  if (subtitle.isNotEmpty)
                    Text(
                      subtitle,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            if (station.zone != null && station.zone!.isNotEmpty)
              Text(
                station.zone!,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Bolds the part of the name the user typed.
class _HighlightedName extends StatelessWidget {
  const _HighlightedName({required this.name, required this.query});

  final String name;
  final String query;

  @override
  Widget build(BuildContext context) {
    final TextStyle? base = Theme.of(context).textTheme.bodyLarge;
    final int index = query.isEmpty
        ? -1
        : name.toLowerCase().indexOf(query.toLowerCase());
    if (index < 0 || index + query.length > name.length) {
      return Text(name, style: base, maxLines: 2);
    }
    return RichText(
      maxLines: 2,
      text: TextSpan(
        style: base,
        children: <TextSpan>[
          TextSpan(text: name.substring(0, index)),
          TextSpan(
            text: name.substring(index, index + query.length),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          TextSpan(text: name.substring(index + query.length)),
        ],
      ),
    );
  }
}
