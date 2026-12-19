import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_failure.dart';
import '../../localization/app_strings.dart';
import '../../models/pnr_status.dart';
import '../../providers/app_providers.dart';
import '../../services/rail_data_provider.dart';
import '../../widgets/provenance_badge.dart';
import '../../widgets/section_card.dart';
import '../../widgets/state_views.dart';

class PnrScreen extends ConsumerStatefulWidget {
  const PnrScreen({super.key});

  @override
  ConsumerState<PnrScreen> createState() => _PnrScreenState();
}

class _PnrScreenState extends ConsumerState<PnrScreen> {
  final TextEditingController _controller = TextEditingController();
  bool _loading = false;
  String? _inputError;
  PnrStatus? _result;
  AppFailure? _failure;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Local validation runs before any request, so an invalid PNR never leaves the
  /// device and never spends quota.
  Future<void> _check() async {
    final AppStrings s = AppStrings.of(context);
    final String value = _controller.text.trim();

    if (!RegExp(r'^[0-9]{10}$').hasMatch(value)) {
      setState(() {
        _inputError = s.pnrInvalid;
        _result = null;
        _failure = null;
      });
      return;
    }

    setState(() {
      _inputError = null;
      _loading = true;
      _result = null;
      _failure = null;
    });

    try {
      final PnrStatus result = await ref
          .read(journeyRepositoryProvider)
          .pnrFor(value);
      if (!mounted) {
        return;
      }
      setState(() {
        _result = result;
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
    final bool supported = ref.watch(journeyRepositoryProvider).canCheckPnr;

    return Scaffold(
      appBar: AppBar(title: Text(s.pnrStatus)),
      body: supported
          ? ListView(
              padding: const EdgeInsets.all(16),
              children: <Widget>[
                TextField(
                  controller: _controller,
                  keyboardType: TextInputType.number,
                  maxLength: 10,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _check(),
                  decoration: InputDecoration(
                    labelText: s.pnrLabel,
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
                if (_failure != null) _failureView(s),
                if (_result != null) _resultView(s, _result!),
              ],
            )
          : const UnavailableView(),
    );
  }

  Widget _failureView(AppStrings s) {
    final AppFailure failure = _failure!;
    if (failure is DataUnavailableFailure ||
        failure is CapabilityNotSupported) {
      return const UnavailableView();
    }
    return ErrorView(message: failure.message, onRetry: _check);
  }

  Widget _resultView(AppStrings s, PnrStatus result) {
    final ThemeData theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SectionCard(
          title: result.trainName ?? result.trainNumber,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                result.chartPrepared
                    ? (result.chartStatus ?? s.chartPrepared)
                    : (result.chartStatus ?? s.chartNotPrepared),
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              for (final PnrPassenger passenger in result.passengers)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: <Widget>[
                      SizedBox(
                        width: 28,
                        child: Text(
                          '${passenger.index}',
                          style: theme.textTheme.labelMedium,
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(passenger.summary),
                            if (passenger.bookingStatus.isNotEmpty &&
                                passenger.bookingStatus !=
                                    passenger.currentStatus)
                              Text(
                                '${s.bookedAs}: ${passenger.bookingStatus}',
                                style: theme.textTheme.labelSmall,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              ProvenanceBadge(meta: result.meta),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          s.pnrPrivacyNote,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
