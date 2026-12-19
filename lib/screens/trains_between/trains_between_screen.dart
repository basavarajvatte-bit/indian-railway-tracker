import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors/app_failure.dart';
import '../../localization/app_strings.dart';
import '../../models/trains_between.dart';
import '../../navigation/app_router.dart';
import '../../providers/app_providers.dart';
import '../../repositories/train_repository.dart';
import '../../widgets/provenance_badge.dart';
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
      await ref.read(trainRepositoryProvider).downloadPack(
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
    final String title = '${widget.fromCode} → ${widget.toCode}';

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: FutureBuilder<List<TrainsBetweenResult>>(
        future: _results,
        builder: (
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
          if (rows.isEmpty) {
            return EmptyView(message: s.noTrainsBetween);
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            itemCount: rows.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (BuildContext context, int index) {
              final TrainsBetweenResult row = rows[index];
              return Card(
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => context.push(
                    Routes.train(row.train.number, name: row.train.name),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          '${row.train.number} · ${row.train.name}',
                          style: Theme.of(context).textTheme.bodyLarge,
                          maxLines: 2,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${widget.fromCode} ${row.fromDeparture ?? '--:--'}'
                          '${row.crossesMidnight ? ' (day ${row.toDay})' : ''}'
                          '   →   '
                          '${widget.toCode} ${row.toArrival ?? '--:--'}',
                        ),
                        const SizedBox(height: 10),
                        ProvenanceBadge(meta: row.train.meta),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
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
