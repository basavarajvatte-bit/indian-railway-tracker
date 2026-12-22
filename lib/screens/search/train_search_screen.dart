import 'package:flutter/material.dart';

import '../../core/time_format.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors/app_failure.dart';
import '../../localization/app_strings.dart';
import '../../models/train.dart';
import '../../navigation/app_router.dart';
import '../../providers/app_providers.dart';
import '../../providers/library_controller.dart';
import '../../widgets/provenance_badge.dart';
import '../../widgets/state_views.dart';

class TrainSearchScreen extends ConsumerStatefulWidget {
  const TrainSearchScreen({this.initialQuery, super.key});

  /// Pre-filled when the user tapped a recent search on the home screen.
  final String? initialQuery;

  @override
  ConsumerState<TrainSearchScreen> createState() => _TrainSearchScreenState();
}

class _TrainSearchScreenState extends ConsumerState<TrainSearchScreen> {
  final TextEditingController _controller = TextEditingController();
  Future<List<Train>>? _results;
  bool _downloading = false;
  int _received = 0;
  int? _total;

  /// What the user actually typed, so an empty result can say the right thing.
  String _lastQuery = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    final String? initial = widget.initialQuery;
    if (initial != null && initial.trim().isNotEmpty) {
      _controller.text = initial;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _search(initial);
        }
      });
    }
  }

  void _search(String query) {
    final String trimmed = query.trim();
    _lastQuery = trimmed;
    if (trimmed.isEmpty) {
      setState(() => _results = null);
      return;
    }
    // Remembered on the device only, so the home screen can offer it again.
    ref.read(libraryControllerProvider.notifier).recordSearch(trimmed);
    setState(
      () => _results = ref.read(trainRepositoryProvider).search(trimmed),
    );
  }

  Future<void> _download() async {
    setState(() {
      _downloading = true;
      _received = 0;
      _total = null;
    });
    try {
      await ref
          .read(trainRepositoryProvider)
          .downloadPack(
            onProgress: (int received, int? total) {
              if (mounted) {
                setState(() {
                  _received = received;
                  _total = total;
                });
              }
            },
          );
      if (!mounted) {
        return;
      }
      setState(() {
        _downloading = false;
        _results = null;
      });
      _search(_controller.text);
    } on AppFailure catch (failure) {
      if (!mounted) {
        return;
      }
      setState(() => _downloading = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(failure.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings s = AppStrings.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(s.searchTrain)),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _controller,
              textInputAction: TextInputAction.search,
              onSubmitted: _search,
              decoration: InputDecoration(
                hintText: s.searchHint,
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
      return EmptyView(message: s.emptySearchHint, icon: Icons.train_outlined);
    }
    return FutureBuilder<List<Train>>(
      future: _results,
      builder: (BuildContext context, AsyncSnapshot<List<Train>> snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const LoadingView();
        }
        if (snapshot.hasError) {
          final Object error = snapshot.error!;
          if (error is DataUnavailableFailure) {
            return _PackCard(
              message: s.packNotDownloaded,
              downloading: _downloading,
              received: _received,
              total: _total,
              onDownload: _download,
            );
          }
          return ErrorView(
            message: error is AppFailure ? error.message : s.errorGeneric,
            onRetry: () => _search(_controller.text),
          );
        }
        final List<Train> trains = snapshot.data ?? const <Train>[];
        if (trains.isEmpty) {
          // A number that is not in the pack is not "nothing found": say why.
          final bool looksLikeNumber = RegExp(r'^[0-9]{4,5}$')
              .hasMatch(_lastQuery);
          return EmptyView(
            message: looksLikeNumber ? s.trainNotInPack : s.noResults,
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          itemCount: trains.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (BuildContext context, int index) {
            final Train train = trains[index];
            return Card(
              child: InkWell(
                onTap: () =>
                    context.push(Routes.train(train.number, name: train.name)),
                borderRadius: BorderRadius.circular(16),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '${train.number} · ${train.name}',
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${train.fromCode} ${formatClock(train.departure)}  →  '
                        '${train.toCode} ${formatClock(train.arrival)}',
                      ),
                      const SizedBox(height: 10),
                      ProvenanceBadge(meta: train.meta),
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

class _PackCard extends StatelessWidget {
  const _PackCard({
    required this.message,
    required this.downloading,
    required this.received,
    required this.total,
    required this.onDownload,
  });

  final String message;
  final bool downloading;
  final int received;
  final int? total;
  final Future<void> Function() onDownload;

  @override
  Widget build(BuildContext context) {
    final AppStrings s = AppStrings.of(context);
    final ThemeData theme = Theme.of(context);
    final double? progress = total != null && total! > 0
        ? received / total!
        : null;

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
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          if (downloading) ...<Widget>[
            LinearProgressIndicator(value: progress),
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
