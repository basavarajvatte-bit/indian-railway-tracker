import 'package:go_router/go_router.dart';

import '../screens/about/about_screen.dart';
import '../screens/live/live_status_screen.dart';
import '../screens/pnr/pnr_screen.dart';
import '../screens/search/train_search_screen.dart';
import '../screens/settings/settings_screen.dart';
import '../screens/station/station_picker_screen.dart';
import '../screens/trains_between/trains_between_screen.dart';
import '../features/vacant_berths/seat_plan_screen.dart';
import '../screens/station/station_screen.dart';
import '../screens/train/train_detail_screen.dart';

class Routes {
  const Routes._();

  static const String home = '/';
  static const String search = '/search';
  static const String live = '/live';
  static const String pnr = '/pnr';
  static const String station = '/station';
  static const String stationPicker = '/station-picker';
  static const String seatPlan = '/seat-plan';
  static String trainsBetween(
    String from,
    String to, {
    String? fromName,
    String? toName,
  }) {
    final List<String> parts = <String>[
      'from=${Uri.encodeComponent(from)}',
      'to=${Uri.encodeComponent(to)}',
      if (fromName != null) 'fn=${Uri.encodeComponent(fromName)}',
      if (toName != null) 'tn=${Uri.encodeComponent(toName)}',
    ];
    return '/between?${parts.join('&')}';
  }

  static const String settings = '/settings';
  static const String about = '/about';
  static String train(String number, {String? name}) => name == null
      ? '/train/$number'
      : '/train/$number?name=${Uri.encodeComponent(name)}';
}

final GoRouter appRouter = GoRouter(
  initialLocation: Routes.seatPlan,
  routes: <RouteBase>[
    // The app opens straight into the seat plan. Every other screen keeps its
    // route and its code, it is simply not reachable from the UI any more.
    GoRoute(path: Routes.home, builder: (_, __) => const SeatPlanScreen()),
    GoRoute(
      path: Routes.search,
      builder: (_, GoRouterState state) =>
          TrainSearchScreen(initialQuery: state.uri.queryParameters['q']),
    ),
    GoRoute(
      path: '/train/:number',
      builder: (_, GoRouterState state) => TrainDetailScreen(
        trainNumber: state.pathParameters['number'] ?? '',
        trainName: state.uri.queryParameters['name'],
      ),
    ),
    GoRoute(path: Routes.live, builder: (_, __) => const LiveStatusScreen()),
    GoRoute(path: Routes.pnr, builder: (_, __) => const PnrScreen()),
    GoRoute(path: Routes.station, builder: (_, __) => const StationScreen()),
    GoRoute(path: Routes.seatPlan, builder: (_, __) => const SeatPlanScreen()),
    GoRoute(
      path: '/between',
      builder: (_, GoRouterState state) => TrainsBetweenScreen(
        fromCode: state.uri.queryParameters['from'] ?? '',
        toCode: state.uri.queryParameters['to'] ?? '',
        fromName: state.uri.queryParameters['fn'],
        toName: state.uri.queryParameters['tn'],
      ),
    ),
    GoRoute(
      path: Routes.stationPicker,
      builder: (_, __) => const StationPickerScreen(),
    ),
    GoRoute(path: Routes.settings, builder: (_, __) => const SettingsScreen()),
    GoRoute(path: Routes.about, builder: (_, __) => const AboutScreen()),
  ],
);
