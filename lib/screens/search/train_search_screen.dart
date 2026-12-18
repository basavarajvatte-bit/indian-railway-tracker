import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors/app_failure.dart';
import '../../localization/app_strings.dart';
import '../../models/train.dart';
import '../../navigation/app_router.dart';
import '../../providers/app_providers.dart';
import '../../widgets/provenance_badge.dart';
import '../../widgets/state_views.dart';

class TrainSearchScreen extends ConsumerStatefulWidget {
  const TrainSearchScreen({super.key});

  @override
  ConsumerState<TrainSearchScreen> createState() => _TrainSearchScreenState();
}

class _TrainSearchScreenState extends ConsumerState<TrainSearchScreen> {
  final TextEditingController _controller = TextEditingController();
  Future<List<Train>>? _results;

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
    final repository = ref.read(trainRepositoryProvider);
    setState(() => _results = repository.search(trimmed));
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings s = AppStrings.of(context);
    final bool canSearch = ref.watch(trainRepositoryProvider).canSearch;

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
          Expanded(child: _body(s, canSearch)),
        ],
      ),
    );
  }

  Widget _body(AppStrings s, bool canSearch) {
    if (!canSearch) {
      return const UnavailableView();
    }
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
          final String message = error is AppFailure
              ? error.message
              : s.errorGeneric;
          return ErrorView(
            message: message,
            onRetry: () => _search(_controller.text),
          );
        }
        final List<Train> trains = snapshot.data ?? const <Train>[];
        if (trains.isEmpty) {
          return EmptyView(message: s.noResults);
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          itemCount: trains.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (BuildContext context, int index) {
            final Train train = trains[index];
            return Card(
              child: InkWell(
                onTap: () => context.push(Routes.train(train.number)),
                borderRadius: BorderRadius.circular(16),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              '${train.number} · ${train.name}',
                              style: Theme.of(context).textTheme.bodyLarge,
                            ),
                          ),
                          Text(
                            train.category,
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${train.fromCode} ${train.departure} → '
                        '${train.toCode} ${train.arrival}',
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
