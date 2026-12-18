import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../localization/app_strings.dart';
import '../../providers/app_providers.dart';
import '../../widgets/section_card.dart';
import '../../widgets/state_views.dart';

class TrainDetailScreen extends ConsumerWidget {
  const TrainDetailScreen({required this.trainNumber, super.key});

  final String trainNumber;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings s = AppStrings.of(context);
    final bool canShowTimetable =
        ref.watch(trainRepositoryProvider).canSearch;

    return Scaffold(
      appBar: AppBar(title: Text('$trainNumber')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          SectionCard(
            title: s.timetable,
            child: canShowTimetable
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(s.comingSoon),
                  )
                : const UnavailableView(),
          ),
        ],
      ),
    );
  }
}
