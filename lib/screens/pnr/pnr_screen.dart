import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../localization/app_strings.dart';
import '../../providers/app_providers.dart';
import '../../services/rail_data_provider.dart';
import '../../widgets/state_views.dart';

class PnrScreen extends ConsumerStatefulWidget {
  const PnrScreen({super.key});

  @override
  ConsumerState<PnrScreen> createState() => _PnrScreenState();
}

class _PnrScreenState extends ConsumerState<PnrScreen> {
  final TextEditingController _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Local validation runs before any request, so an invalid PNR never leaves
  /// the device and never spends quota.
  void _submit() {
    final AppStrings s = AppStrings.of(context);
    final String value = _controller.text.trim();
    if (value.length != 10 || int.tryParse(value) == null) {
      setState(() => _error = s.pnrInvalid);
      return;
    }
    setState(() => _error = null);
    // Lookup is wired in Phase 5, once an authorised source exists.
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings s = AppStrings.of(context);
    final bool supported =
        ref.watch(railDataProviderProvider).supports(RailCapability.pnr);

    return Scaffold(
      appBar: AppBar(title: Text(s.pnrStatus)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          TextField(
            controller: _controller,
            keyboardType: TextInputType.number,
            maxLength: 10,
            decoration: InputDecoration(
              labelText: s.pnrLabel,
              errorText: _error,
            ),
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: supported ? _submit : null,
            child: Text(s.checkStatus),
          ),
          const SizedBox(height: 24),
          if (!supported) const UnavailableView(),
        ],
      ),
    );
  }
}
