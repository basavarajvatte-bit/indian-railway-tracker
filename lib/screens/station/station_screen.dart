import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../localization/app_strings.dart';
import '../../providers/app_providers.dart';
import '../../services/rail_data_provider.dart';
import '../../widgets/state_views.dart';

class StationScreen extends ConsumerWidget {
  const StationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings s = AppStrings.of(context);
    final bool supported = ref
        .watch(railDataProviderProvider)
        .supports(RailCapability.stationBoard);

    return Scaffold(
      appBar: AppBar(title: Text(s.stationBoard)),
      body: supported
          ? EmptyView(message: s.comingSoon, icon: Icons.table_chart_outlined)
          : const UnavailableView(),
    );
  }
}
