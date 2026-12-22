import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors/app_failure.dart';
import '../../localization/app_strings.dart';
import '../../models/trains_between.dart';
import '../../navigation/app_router.dart';
import '../../providers/app_providers.dart';
import '../../repositories/train_repository.dart';
import '../../widgets/state_views.dart';

/// Trains that stop at both stations, read from the offline pack.
class TrainsBetweenScreen extends ConsumerStatefulWidget {
  const TrainsBetweenScreen({
    required this.fromCode,
    required this.toCode,
    this.fromName,
    this.toName,
    super.key,
  });

  final String fromCode;
  final String toCode;
  final String? fromName;
  final String? toName;

  @override
  ConsumerState<TrainsBetweenScreen> createState() =>
      _TrainsBetweenScreenState();
}

class _TrainsBetweenScreenState extends ConsumerState<TrainsBetweenScreen> {
  Future<List<TrainsBetweenResult>>? _results;
  bool _downloading = false;
  int _received = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final TrainRepository repository = ref.read(trainRepositoryProvider);
    setState(() {
      _results = repository.trainsBetween(widget.fromCode, widget.toCode);
    });
  }

  Future<void> _download() async {
    setState(() {
      _downloading = true;
      _received = 0;
    });
    try {
      await ref
          .read(trainRepositoryProvider)
          .downloadPack(
            onProgress: (int received, int? total) {
              if (mounted) {
                setState(() => _received = received);
              }
            },
          );
      if (mounted) {
        setState(() => _downloading = false);
        _load();
      }
    } on AppFailure catch (failure) {
      if (mounted) {
        setState(() => _downloading = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings s = AppStrings.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(s.searchResults)),
      body: FutureBuilder<List<TrainsBetweenResult>>(
        future: _results,
        builder:
            (
              BuildContext context,
              AsyncSnapshot<List<TrainsBetweenResult>> snapshot,
            ) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const LoadingView();
              }
              if (snapshot.hasError) {
                final Object error = snapshot.error!;
                if (error is DataUnavailableFailure) {
                  return _PackCard(
                    downloading: _downloading,
                    received: _received,
                    onDownload: _download,
                  );
                }
                return ErrorView(
                  message: error is AppFailure ? error.message : s.errorGeneric,
                  onRetry: _load,
                );
              }
              final List<TrainsBetweenResult> rows =
                  snapshot.data ?? const <TrainsBetweenResult>[];
              return ListView.separated(
                padding: const EdgeInsets.only(bottom: 24),
                itemCount: rows.isEmpty ? 2 : rows.length + 1,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (BuildContext context, int index) {
                  if (index == 0) {
                    return _Header(
                      fromCode: widget.fromCode,
                      toCode: widget.toCode,
                      fromName: widget.fromName,
                      toName: widget.toName,
                    );
                  }
                  if (rows.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        s.noTrainsBetween,
                        textAlign: TextAlign.center,
                      ),
                    );
                  }
                  final TrainsBetweenResult row = rows[index - 1];
                  return _ResultRow(
                    row: row,
                    fromCode: widget.fromCode,
                    toCode: widget.toCode,
                    onTap: () => context.push(
                      Routes.train(row.train.number, name: row.train.name),
                    ),
                  );
                },
              );
            },
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.fromCode,
    required this.toCode,
    this.fromName,
    this.toName,
  });

  final String fromCode;
  final String toCode;
  final String? fromName;
  final String? toName;

  @override
  Widget build(BuildContext context) {
    final AppStrings s = AppStrings.of(context);
    final ThemeData theme = Theme.of(context);

    return Container(
      color: theme.colorScheme.surfaceContainerHighest,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                fromCode,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 10),
                child: Icon(Icons.arrow_forward, size: 18),
              ),
              Text(
                toCode,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          if (fromName != null || toName != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                '${fromName ?? fromCode}  →  ${toName ?? toCode}',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          const SizedBox(height: 6),
          // The offline dataset carries no running days, so saying nothing is
          // the only honest option. This line explains why the rows are bare.
          Text(
            s.runDaysNotInData,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({
    required this.row,
    required this.fromCode,
    required this.toCode,
    required this.onTap,
  });

  final TrainsBetweenResult row;
  final String fromCode;
  final String toCode;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final String? duration = row.durationLabel;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    row.train.number,
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  row.fromDeparture ?? '--:--',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Column(
                      children: <Widget>[
                        Text(
                          duration ?? '',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        Container(
                          height: 1,
                          color: theme.colorScheme.outlineVariant,
                          margin: const EdgeInsets.symmetric(vertical: 2),
                        ),
                      ],
                    ),
                  ),
                ),
                Text(
                  row.toArrival ?? '--:--',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Text(
                    row.train.name,
                    style: theme.textTheme.bodyLarge,
                    maxLines: 2,
                  ),
                ),
                if (row.trainType != null && row.trainType!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Text(
                      row.trainType!,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
            ),
            if (row.crossesMidnight)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  'Arrives day ${row.toDay}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PackCard extends StatelessWidget {
  const _PackCard({
    required this.downloading,
    required this.received,
    required this.onDownload,
  });

  final bool downloading;
  final int received;
  final Future<void> Function() onDownload;

  @override
  Widget build(BuildContext context) {
    final AppStrings s = AppStrings.of(context);
    final ThemeData theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Icon(
            Icons.download_outlined,
            size: 40,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(height: 12),
          Text(s.packNotDownloaded, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          if (downloading) ...<Widget>[
            const LinearProgressIndicator(),
            const SizedBox(height: 8),
            Text(
              '${s.downloadingTimetable}  ${(received / 1024 / 1024).toStringAsFixed(1)} MB',
              style: theme.textTheme.labelSmall,
            ),
          ] else
            FilledButton(
              onPressed: () => onDownload(),
              child: Text(s.downloadTimetable),
            ),
        ],
      ),
    );
  }
}
