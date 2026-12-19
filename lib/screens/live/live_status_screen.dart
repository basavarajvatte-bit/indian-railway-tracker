import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_failure.dart';
import '../../localization/app_strings.dart';
import '../../models/data_meta.dart';
import '../../models/train_status.dart';
import '../../providers/app_providers.dart';
import '../../services/rail_data_provider.dart';
import '../../widgets/provenance_badge.dart';
import '../../widgets/state_views.dart';

class LiveStatusScreen extends ConsumerStatefulWidget {
  const LiveStatusScreen({super.key});

  @override
  ConsumerState<LiveStatusScreen> createState() => _LiveStatusScreenState();
}

class _LiveStatusScreenState extends ConsumerState<LiveStatusScreen> {
  final TextEditingController _controller = TextEditingController();
  bool _loading = false;
  String? _inputError;
  TrainStatus? _status;
  AppFailure? _failure;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    final AppStrings s = AppStrings.of(context);
    final String value = _controller.text.trim();

    if (!RegExp(r'^[0-9]{4,5}$').hasMatch(value)) {
      setState(() {
        _inputError = s.trainNumberInvalid;
        _status = null;
        _failure = null;
      });
      return;
    }

    setState(() {
      _inputError = null;
      _loading = true;
      _failure = null;
      _status = null;
    });

    try {
      final TrainStatus status = await ref
          .read(journeyRepositoryProvider)
          .statusFor(value);
      if (!mounted) {
        return;
      }
      setState(() {
        _status = status;
        _loading = false;
      });
    } on AppFailure catch (failure) {
      if (!mounted) {
        return;
      }
      setState(() {
        _failure = failure;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings s = AppStrings.of(context);
    final bool supported = ref.watch(journeyRepositoryProvider).canCheckLive;

    return Scaffold(
      appBar: AppBar(title: Text(s.liveStatus)),
      body: supported
          ? ListView(
              padding: const EdgeInsets.all(16),
              children: <Widget>[
                TextField(
                  controller: _controller,
                  keyboardType: TextInputType.number,
                  maxLength: 5,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _check(),
                  decoration: InputDecoration(
                    labelText: s.trainNumberLabel,
                    hintText: '12951',
                    errorText: _inputError,
                  ),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: _loading ? null : _check,
                  child: Text(s.checkStatus),
                ),
                const SizedBox(height: 20),
                if (_loading) const LoadingView(),
                if (_failure != null)
                  _FailureView(failure: _failure!, onRetry: _check),
                if (_status != null) _StatusCard(status: _status!),
              ],
            )
          : const UnavailableView(),
    );
  }
}

class _FailureView extends StatelessWidget {
  const _FailureView({required this.failure, required this.onRetry});

  final AppFailure failure;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    // A missing authorised source is not an error to retry: it is a fact.
    if (failure is DataUnavailableFailure ||
        failure is CapabilityNotSupported) {
      return const UnavailableView();
    }
    return ErrorView(message: failure.message, onRetry: onRetry);
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.status});

  final TrainStatus status;

  @override
  Widget build(BuildContext context) {
    final AppStrings s = AppStrings.of(context);
    final ThemeData theme = Theme.of(context);
    final DataKind kind = status.meta.effectiveKind();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          status.trainName == null
              ? status.trainNumber
              : '${status.trainNumber} · ${status.trainName}',
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            _Metric(
              label: s.currentStation,
              value: status.currentStationCode ?? s.notAvailable,
            ),
            _Metric(
              label: s.nextStation,
              value: status.nextStationCode ?? s.notAvailable,
            ),
            _Metric(
              label: s.delay,
              value: status.delayMinutes == 0
                  ? s.onTime
                  : '${status.delayMinutes} ${s.minutes}',
            ),
          ],
        ),
        const SizedBox(height: 16),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(value: status.progress, minHeight: 8),
        ),
        const SizedBox(height: 6),
        Text(
          '${s.journeyProgress}: ${(status.progress * 100).round()}%',
          style: theme.textTheme.labelSmall,
        ),
        if (kind == DataKind.scheduled) ...<Widget>[
          const SizedBox(height: 12),
          Text(
            s.timetableOnlyNotice,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        const SizedBox(height: 14),
        ProvenanceBadge(meta: status.meta),
      ],
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(label, style: theme.textTheme.labelSmall),
          const SizedBox(height: 2),
          Text(value, style: theme.textTheme.bodyLarge),
        ],
      ),
    );
  }
}
