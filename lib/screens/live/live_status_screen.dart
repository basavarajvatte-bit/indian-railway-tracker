import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../localization/app_strings.dart';
import '../../providers/app_providers.dart';
import '../../services/rail_data_provider.dart';
import '../../widgets/state_views.dart';

class LiveStatusScreen extends ConsumerWidget {
  const LiveStatusScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings s = AppStrings.of(context);
    final bool supported =
        ref.watch(railDataProviderProvider).supports(RailCapability.liveStatus);

    return Scaffold(
      appBar: AppBar(title: Text(s.liveStatus)),
      body: supported ? const _NotBuiltYet() : const UnavailableView(),
    );
  }
}

class _NotBuiltYet extends StatelessWidget {
  const _NotBuiltYet();

  @override
  Widget build(BuildContext context) => EmptyView(
      message: AppStrings.of(context).comingSoon, icon: Icons.sensors);
}
