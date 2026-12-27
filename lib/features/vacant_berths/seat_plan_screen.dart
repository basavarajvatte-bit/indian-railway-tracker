import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../core/config/app_config.dart';
import '../../core/time_format.dart';
import '../../core/stations/station_labels.dart';
import '../../core/errors/app_failure.dart';
import '../../models/data_meta.dart';
import '../../models/train_status.dart';
import '../../providers/app_providers.dart';
import '../../repositories/journey_repository.dart';
import '../../core/library/favourite_train.dart';
import '../../core/library/library_state.dart';
import '../../providers/library_controller.dart';
import '../../repositories/train_repository.dart';
import '../../services/api_client.dart';
import 'capture_script.dart';
import 'chart_coaches.dart';
import 'berth_parser.dart';
import 'chart_runner.dart';
import 'chart_status.dart';
import 'cross_check.dart';
import 'irctc_allowlist.dart';
import 'irctc_chart_api.dart';
import 'irctc_cooldown.dart';
import 'irctc_web_chart_screen.dart';
import 'group_planner.dart';
import 'journey_planner.dart';
import 'route_picker.dart';
import 'schedule_fallback.dart';
import 'route_map_screen.dart';
import 'route_timeline.dart';
import 'timeline_fullscreen.dart';
import 'seat_plan_text.dart';
import 'station_vacancies.dart';

/// The first seven characters of the commit this build came from, so a pasted
/// report says exactly which APK produced it.
String shortBuildSha([String? sha]) {
  final String value = sha ?? AppConfig.gitSha;
  return value.length >= 7 ? value.substring(0, 7) : value;
}

/// Builds the debug report from what the runner saw.
///
/// Pure on purpose: it takes the answers and returns text, so a test can prove
/// that no passenger value ever reaches the report. Field names and counts only.
String buildSeatPlanReport({
  required String train,
  required String from,
  required String to,
  required String date,
  required List<String> log,
  required List<ChartAnswer> answers,
  required List<String> timeouts,
  required int coachCount,
  String? scheduleNote,
  int? readSeconds,
  String? pageTitle,
  int? httpStatus,
  int cooldownSecondsLeft = 0,
  int passengerCount = 1,
  int? seatedCount,
  List<String> skippedCoaches = const <String>[],
  List<String> skipped1a = const <String>[],
}) {
  final StringBuffer buffer = StringBuffer()
    ..writeln('RailPath seat-plan debug')
    ..writeln('build: ${shortBuildSha()}')
    ..writeln('train: $train')
    ..writeln('from: $from')
    ..writeln('to: $to')
    ..writeln('date: $date')
    ..writeln('steps:');
  if (scheduleNote != null) {
    buffer.writeln('  $scheduleNote');
  }
  for (final String line in log) {
    buffer.writeln('  $line');
  }

  // Only coachComposition answers are coaches. Counting the composition answer
  // here is what produced "1 of 0".
  final int answered = answers
      .where((ChartAnswer a) =>
          a.isOk && a.path.toLowerCase().contains('coachcomposition'))
      .length;
  buffer
    ..writeln('coaches answered: $answered of $coachCount')
    ..writeln('timeouts: ${timeouts.isEmpty ? 'none' : timeouts.join(', ')}')
    ..writeln('read time: ${readSeconds ?? 0} seconds')
    ..writeln('passengers: $passengerCount')
    ..writeln('seated: ${seatedCount ?? 0} of $passengerCount')
    ..writeln('skipped 1A coaches: ${skipped1a.length}'
        '${skipped1a.isEmpty ? '' : ' (${skipped1a.join(', ')})'}')
    ..writeln('skipped SL coaches: ${skippedCoaches.length}'
        '${skippedCoaches.isEmpty ? '' : ' (${skippedCoaches.join(', ')})'}');

  // The chart's own flags, values only for these keys and nothing else.
  for (final ChartAnswer answer in answers) {
    if (!answer.path.toLowerCase().contains('traincomposition')) {
      continue;
    }
    final Object? json = answer.json;
    if (json is! Map<String, dynamic>) {
      continue;
    }
    final Object? dto = json['chartStatusResponseDto'];
    buffer.writeln('chart flags:');
    if (dto is Map<String, dynamic>) {
      for (final String key in <String>[
        'chartOneFlag',
        'chartTwoFlag',
        'messageType',
        'chartStatus',
        'messageIndex',
        'remoteStationCode',
      ]) {
        buffer.writeln('  $key = ${dto[key]}');
      }
    } else {
      buffer.writeln('  chartStatusResponseDto missing');
    }
    buffer.writeln('  error = ${json['error']}');
    break;
  }

  // The composition answer lists the page's own vacant count per coach; this is
  // printed next to our count for comparison only, never interpreted.
  final Map<String, int> cddVacant = <String, int>{};
  for (final ChartAnswer answer in answers) {
    if (!answer.isOk ||
        !answer.path.toLowerCase().contains('traincomposition')) {
      continue;
    }
    final Object? json = answer.json;
    if (json is! Map<String, dynamic>) {
      continue;
    }
    final Object? cdd = json['cdd'];
    if (cdd is! List<dynamic>) {
      continue;
    }
    for (final Object? item in cdd) {
      if (item is Map<String, dynamic>) {
        final String name = item['coachName']?.toString() ?? '';
        final Object? vacant = item['vacantBerths'];
        if (name.isNotEmpty && vacant is num) {
          cddVacant[name] = vacant.toInt();
        }
      }
    }
  }

  // Only coachComposition carries the berth fields; trainComposition never does.
  const List<String> berthKeys = <String>[
    'berthNo',
    'berthCode',
    'from',
    'to',
    'enable',
    'cabinCoupeNameNo',
  ];
  const List<String> splitKeys = <String>[
    'splitNo',
    'from',
    'to',
    'quota',
    'occupancy'
  ];
  const List<String> distinctKeys = <String>[
    'berthCode',
    'occupancy',
    'quota',
    'enable',
    'from',
    'to'
  ];

  final List<ChartAnswer> coachAnswers = answers
      .where((ChartAnswer a) =>
          a.isOk && a.path.toLowerCase().contains('coachcomposition'))
      .toList(growable: false);

  final Map<String, Set<String>> distinct = <String, Set<String>>{};
  bool printedSample = false;
  bool printedS = false;
  bool printedB = false;

  for (final ChartAnswer answer in coachAnswers) {
    final Object? json = answer.json;
    if (json is! Map<String, dynamic>) {
      continue;
    }
    final Object? bdd = json['bdd'];
    if (bdd is! List<dynamic>) {
      continue;
    }
    final String name = json['coachName']?.toString() ?? answer.path;
    // Berths of this coach with at least one free stretch. A comparison with the
    // page's own count; nothing is concluded from the difference.
    int ours = 0;
    for (final Object? berth in bdd) {
      if (berth is! Map<String, dynamic>) {
        continue;
      }
      final Object? bsd = berth['bsd'];
      if (bsd is! List<dynamic>) {
        continue;
      }
      for (final Object? split in bsd) {
        if (split is Map<String, dynamic> && split['occupancy'] == false) {
          ours++;
          break;
        }
      }
    }
    buffer.writeln('coach: $name · ${bdd.length} berths');
    buffer.writeln(
      'coach $name: cdd.vacantBerths = ${cddVacant[name] ?? 'pata nahi'}, '
      'hamare hisab se = $ours',
    );

    // Berth 1-8 for one sleeper and one 3A coach, so R and P can be checked.
    final bool wantS = name.startsWith('S');
    final bool wantB = name.startsWith('B');
    if ((wantS && !printedS) || (wantB && !printedB)) {
      if (wantS) {
        printedS = true;
      } else {
        printedB = true;
      }
      final List<String> first8 = <String>[];
      for (final Object? berth in bdd) {
        if (berth is! Map<String, dynamic>) {
          continue;
        }
        final Object? no = berth['berthNo'];
        if (no is num && no.toInt() >= 1 && no.toInt() <= 8) {
          first8.add('${no.toInt()}=${berth['berthCode']}');
        }
      }
      buffer.writeln('  berth 1-8: ${first8.join(', ')}');
    }

    if (!printedSample && bdd.isNotEmpty) {
      printedSample = true;
      buffer.writeln('  sample berths:');
      for (final Object? berth in bdd.take(6)) {
        if (berth is! Map<String, dynamic>) {
          continue;
        }
        final List<String> parts = <String>[];
        for (final String key in berthKeys) {
          if (berth.containsKey(key)) {
            parts.add('$key=${berth[key]}');
          }
        }
        buffer.writeln('    - ${parts.join(', ')}');
        final Object? bsd = berth['bsd'];
        if (bsd is List<dynamic>) {
          for (final Object? split in bsd) {
            if (split is! Map<String, dynamic>) {
              continue;
            }
            final List<String> sp = <String>[];
            for (final String key in splitKeys) {
              if (split.containsKey(key)) {
                sp.add('$key=${split[key]}');
              }
            }
            buffer.writeln('        bsd: ${sp.join(', ')}');
          }
        }
      }
    }

    void collect(Map<String, dynamic> node) {
      node.forEach((String key, Object? value) {
        if (distinctKeys.contains(key) &&
            (value is String || value is num || value is bool)) {
          (distinct[key] ??= <String>{}).add(value.toString());
        }
        if (value is Map<String, dynamic>) {
          collect(value);
        } else if (value is List<dynamic>) {
          for (final Object? item in value) {
            if (item is Map<String, dynamic>) {
              collect(item);
            }
          }
        }
      });
    }

    collect(json);
  }

  if (distinct.isNotEmpty) {
    buffer.writeln('distinct values across all coaches:');
    distinct.forEach((String key, Set<String> values) {
      final List<String> list = values.toList()..sort();
      final int limit = key == 'from' || key == 'to' ? 10 : 40;
      buffer.writeln('  $key: ${list.take(limit).join(', ')}');
    });
  }

  return buffer.toString();
}

/// One screen, one tap: train, From, To, date. The app reports the chart status
/// and, when the berth fields are known, the plan.
class SeatPlanScreen extends ConsumerStatefulWidget {
  const SeatPlanScreen({
    this.trainNumber,
    this.fromCode,
    this.toCode,
    super.key,
  });

  final String? trainNumber;
  final String? fromCode;
  final String? toCode;

  @override
  ConsumerState<SeatPlanScreen> createState() => _SeatPlanScreenState();
}

class _SeatPlanScreenState extends ConsumerState<SeatPlanScreen> {
  late final TextEditingController _train;
  late final TextEditingController _from;
  late final TextEditingController _to;
  final TextEditingController _stationFilter = TextEditingController();
  DateTime _date = DateTime.now();

  /// The train's stations, once "Route dekho" has been pressed.
  List<StopTime>? _route;
  bool _loadingRoute = false;
  String? _fromCode;
  String? _toCode;

  late final WebViewController _web;
  ChartRunner? _runner;
  bool _pageReady = false;

  bool _running = false;
  String _progress = '';
  String? _error;
  ChartStatus? _status;
  List<ChartCoach> _coaches = const <ChartCoach>[];
  String? _debugReport;
  String? _planText;
  String? _scheduleDebug;
  bool _forceRefresh = false;
  IrctcCooldown _cooldown = IrctcCooldown();

  /// False until the stored cool-down has been read, so nothing starts before
  /// the app knows whether it is allowed to.
  bool _cooldownReady = false;

  bool get _cooldownBlocks => !_cooldownReady || _cooldown.isActive;

  Future<void> _loadCooldown() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      if (!mounted) {
        return;
      }
      setState(() {
        _cooldown = IrctcCooldown(
          save: (String value) => prefs.setString(kCooldownKey, value),
          load: () => prefs.getString(kCooldownKey),
        );
        _cooldownReady = true;
      });
    } on Exception {
      if (mounted) {
        setState(() => _cooldownReady = true);
      }
    }
  }

  String? _pageTitle;

  /// Sleeper coaches are skipped by default: the plan is meant for the rest.
  bool _seeSleeper = false;
  bool _seeFirstAc = false;
  int _passengerCount = 1;
  bool _sitTogether = true;
  GroupPlan? _group;
  Object? _groupKey;
  List<String> _skippedCoaches = const <String>[];
  List<CoachVacancies> _vacancies = const <CoachVacancies>[];
  int _coachesRead = 0;
  List<String> _missingCoaches = const <String>[];
  String _lastTrain = '';
  String _lastFrom = '';
  String _lastTo = '';
  String? _crossCheckText;
  String _lastJDate = '';
  String _lastRemote = '';
  String _lastSource = '';
  List<StopTime> _lastStops = const <StopTime>[];
  DateTime? _lastReadAt;
  int? _readSeconds;
  int _lookupCount = 0;
  TrainStatus? _live;
  bool _liveTried = false;

  @override
  void initState() {
    super.initState();
    _train = TextEditingController(text: widget.trainNumber ?? '');
    _from = TextEditingController(text: widget.fromCode ?? '');
    _to = TextEditingController(text: widget.toCode ?? '');
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel(
        ChartRunner.channel,
        onMessageReceived: (JavaScriptMessage message) =>
            _runner?.onMessage(message.message),
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          // Only IRCTC may be opened in this WebView.
          onNavigationRequest: (NavigationRequest request) =>
              IrctcAllowlist.mayNavigate(request.url)
                  ? NavigationDecision.navigate
                  : NavigationDecision.prevent,
          onPageFinished: (String url) async {
            try {
              final Object title =
                  await _web.runJavaScriptReturningResult('document.title');
              final String text = title.toString().replaceAll('"', '').trim();
              if (text.isNotEmpty && mounted) {
                setState(() => _pageTitle = text);
              }
            } on Exception {
              // a title is a bonus, not a requirement
            }
            try {
              await _web.runJavaScript(CaptureScript.source);
            } on Exception {
              // capture is a bonus, not a requirement
            }
            if (mounted) {
              setState(() => _pageReady = true);
            }
          },
        ),
      )
      ..loadRequest(Uri.parse('https://www.irctc.co.in/online-charts/'));
    _runner = ChartRunner(_web);
    _loadCooldown();
    StationLabels.load();
  }

  @override
  void dispose() {
    _train.dispose();
    _from.dispose();
    _to.dispose();
    super.dispose();
  }

  Future<List<StopTime>> _stopsFor(String train) async {
    final TrainRepository repository = ref.read(trainRepositoryProvider);
    try {
      final List<dynamic> stops = await repository.stops(train);
      if (stops.length >= 2) {
        final List<StopTime> fromPack = stops
            .map(
              (dynamic s) => StopTime(
                code: s.stationCode as String,
                day: (s.day as int?) ?? 1,
                arrival: s.arrival as String?,
                departure: s.departure as String?,
                km: s.distanceKm as int?,
              ),
            )
            .toList(growable: false);
        // The pack has no distances and no coordinates. One Worker call fills
        // both in; if it fails the pack stops are still usable.
        if (!needsWorkerSchedule(fromPack)) {
          return fromPack;
        }
        try {
          final ApiResponse response =
              await ref.read(apiClientProvider).get('/v1/schedule/$train');
          final List<StopTime>? parsed = ScheduleParser.parse(response.data);
          if (parsed != null && parsed.length >= 2) {
            return parsed;
          }
        } on AppFailure {
          // fall back to the pack, without distances
        }
        return fromPack;
      }
    } on AppFailure {
      // fall through to the Worker schedule
    }

    // Not in the pack: ask the Worker for the provider's schedule.
    try {
      final ApiResponse response =
          await ref.read(apiClientProvider).get('/v1/schedule/$train');
      final List<StopTime>? parsed = ScheduleParser.parse(response.data);
      if (parsed != null) {
        return parsed;
      }
    } on AppFailure {
      // handled by the caller with an honest message
    }
    return const <StopTime>[];
  }

  /// One tap, one call. The Worker only; IRCTC is never asked about live status.
  Future<void> _loadLive() async {
    final String train = _train.text.trim();
    if (train.isEmpty) {
      return;
    }
    final JourneyRepository repository = ref.read(journeyRepositoryProvider);
    setState(() => _liveTried = true);
    if (!repository.canCheckLive) {
      setState(() => _live = null);
      return;
    }
    try {
      final TrainStatus status = await repository.statusFor(train);
      if (mounted) {
        setState(() => _live = status);
      }
    } on AppFailure {
      if (mounted) {
        setState(() => _live = null);
      }
    }
  }

  /// Where the train is, in terms of the rows on screen. When the current
  /// station is a pass-through, the marker sits after the last row it passed.
  int get _liveIndex {
    final TrainStatus? live = _live;
    final List<StopTime>? route = _route;
    if (live == null || route == null || live.currentStationCode == null) {
      return -1;
    }
    final String code = live.currentStationCode!;
    final int exact = route.indexWhere((StopTime s) => s.code == code);
    if (exact >= 0) {
      return exact;
    }
    return -1;
  }

  /// True when the marker is only "after this row", not on it.
  bool get _liveIsAfter {
    final TrainStatus? live = _live;
    final List<StopTime>? route = _route;
    if (live == null || route == null || live.currentStationCode == null) {
      return false;
    }
    if (route.any((StopTime s) => s.code == live.currentStationCode)) {
      return false;
    }
    // The next visible station is the one after the marker.
    final int next =
        route.indexWhere((StopTime s) => s.code == live.nextStationCode);
    return next > 0;
  }

  /// The group plan, recomputed only when one of its inputs changes.
  GroupPlan get _currentGroup {
    final Object key = Object.hash(
      _lastStops.length,
      _lastFrom,
      _to.text.trim().toUpperCase(),
      identityHashCode(_vacancies),
      _passengerCount,
      _sitTogether,
    );
    if (_group == null || _groupKey != key) {
      _groupKey = key;
      _group = planForPassengers(
        stops: _lastStops,
        fromCode: _lastFrom,
        toCode: _to.text.trim().toUpperCase(),
        vacancies: _vacancies,
        count: _passengerCount,
        sitTogether: _sitTogether,
      );
    }
    return _group!;
  }

  List<StopTime> get _visibleStops =>
      RoutePicker.filter(_route ?? const <StopTime>[], _stationFilter.text);

  /// Loads this train's stations: offline pack first, then the Worker schedule.
  Future<void> _loadRoute() async {
    final String train = _train.text.trim();
    if (!RegExp(r'^[0-9]{5}$').hasMatch(train)) {
      setState(() => _error = 'Train number 5 ank ka hona chahiye.');
      return;
    }
    setState(() {
      _loadingRoute = true;
      _error = null;
      _route = null;
      _fromCode = null;
      _toCode = null;
      _stationFilter.clear();
    });
    final List<StopTime> stops = await _stopsFor(train);
    if (!mounted) {
      return;
    }
    unawaited(_loadLive());
    setState(() {
      _loadingRoute = false;
      if (stops.length < 2) {
        _error = 'Is train ka route nahi mila.';
      } else {
        // Only stations the train really stops at can be a From or a To.
        _route = stoppingStops(stops);
      }
    });
  }

  void _tapStation(String code) {
    setState(() {
      if (_fromCode == null) {
        _fromCode = code;
        _toCode = null;
      } else if (_fromCode == code) {
        _fromCode = null;
        _toCode = null;
      } else if (RoutePicker.canBeDestination(_route!, _fromCode, code)) {
        _toCode = code;
      }
      _from.text = _fromCode ?? '';
      _to.text = _toCode ?? '';
    });
  }

  void _swapEnds() {
    setState(() {
      final String? old = _fromCode;
      _fromCode = _toCode;
      _toCode = old;
      _from.text = _fromCode ?? '';
      _to.text = _toCode ?? '';
    });
  }

  void _trainChanged(String value) {
    setState(() {
      _route = null;
      _fromCode = null;
      _toCode = null;
      _from.text = '';
      _to.text = '';
      _stationFilter.clear();
    });
  }

  Future<void> _run() async {
    final String train = _train.text.trim();
    final String from = _from.text.trim().toUpperCase();
    final String to = _to.text.trim().toUpperCase();
    if (train.isEmpty || from.isEmpty || to.isEmpty) {
      setState(() => _error = 'Train number, From aur To teeno chahiye.');
      return;
    }
    if (!_pageReady) {
      setState(
        () => _error =
            'IRCTC page abhi khul raha hai. Ek second baad try karein.',
      );
      return;
    }

    if (!shouldStartLookup(
      cooldownActive: _cooldownBlocks,
      alreadyRunning: _running,
    )) {
      setState(() {
        _error = _cooldownBlocks ? _cooldown.message : _error;
      });
      return;
    }

    final DateTime startedAt = DateTime.now();
    _lookupCount++;
    String two(int v) => v.toString().padLeft(2, '0');
    final String clock = '${two(startedAt.hour)}:${two(startedAt.minute)}:'
        '${two(startedAt.second)}';
    // Nothing from an earlier search may mix into this one.
    _runner?.reset();
    _runner?.log.add('lookup #$_lookupCount start $clock');
    setState(() {
      _running = true;
      _error = null;
      _status = null;
      _coaches = const <ChartCoach>[];
      _planText = null;
      _debugReport = null;
      _crossCheckText = null;
      _vacancies = const <CoachVacancies>[];
      _coachesRead = 0;
      _missingCoaches = const <String>[];
      _skippedCoaches = const <String>[];
      _progress = 'Schedule dekh rahe hain...';
    });

    final List<StopTime> stops = await _stopsFor(train);
    if (stops.length < 2) {
      setState(() {
        _running = false;
        _error = 'Is train ka schedule nahi mila. Pack me bhi nahi hai aur '
            'provider se bhi nahi aaya.';
        _debugReport = _captureText();
      });
      return;
    }

    final int fromIndex = stops.indexWhere((StopTime s) => s.code == from);
    final int toIndex = stops.indexWhere((StopTime s) => s.code == to);
    if (fromIndex < 0 || toIndex < 0) {
      setState(() {
        _running = false;
        _error = 'From ya To station is train ke raste me nahi hai.';
      });
      return;
    }
    if (fromIndex >= toIndex) {
      setState(() {
        _running = false;
        _error = 'To station, From ke baad hona chahiye.';
      });
      return;
    }

    // The chart is keyed on the train's origin date, not the boarding date.
    final DateTime origin = JourneyPlanner.originDate(
      boardingDate: _date,
      boardingDay: stops[fromIndex].day,
    );
    final String jDate = origin.toIso8601String().split('T').first;

    setState(() => _progress = 'Chart status dekh rahe hain...');

    final String cacheKey = chartCacheKey(train, jDate, from);
    final ChartAnswer? cachedAnswer =
        _forceRefresh ? null : _runner!.cached(cacheKey);
    _forceRefresh = false;
    final ChartAnswer composition = cachedAnswer ??
        await _runner!.call(
          path: IrctcChartApi.trainCompositionPath,
          body: <String, Object?>{
            'trainNo': train,
            'jDate': jDate,
            'boardingStation': from,
          },
        );
    if (composition.isOk) {
      _runner!.remember(cacheKey, composition);
    }

    if (!composition.isOk) {
      setState(() {
        _running = false;
        _error =
            'IRCTC page se jawab nahi aaya (status ${composition.status}). '
            'Page pe login/captcha ho to pehle woh poora karein.';
        _debugReport = _captureText();
      });
      return;
    }

    if (composition.isBlocked) {
      _cooldown.start();
      setState(() {
        _running = false;
        _progress = '';
        _error = _cooldown.message;
        _readSeconds = DateTime.now().difference(startedAt).inSeconds;
        _debugReport = _captureText();
      });
      return;
    }

    final ChartStatus status = ChartStatus.parse(composition.json);
    final List<ChartCoach> coaches = ChartCoaches.parse(composition.json);
    if (coaches.isEmpty) {
      setState(() {
        _running = false;
        _status = ChartStatus.parse(composition.json);
        _coaches = const <ChartCoach>[];
        _progress = '';
        _readSeconds = DateTime.now().difference(startedAt).inSeconds;
        _error = 'Is train ke dabbe ki list nahi mili. Shayad chart abhi bana '
            'nahi (chart train chalne se lagbhag 4 ghante pehle banta hai). '
            'Baad me dobara dekho.';
        _debugReport = _captureText();
      });
      return;
    }
    final DateTime? originFromResponse = ChartStatus.originDate(
      composition.json,
    );

    if (status.prepared == ChartPrepared.notPrepared) {
      setState(() {
        _running = false;
        _status = status;
        _coaches = coaches;
        _progress = '';
        _error = 'Is train ka chart abhi bana nahi hai. Chart aam taur pe '
            'gaadi chalne se 8-10 ghante pehle banta hai.';
      });
      return;
    }

    final String? remoteStation = status.remoteStationCode;
    if (remoteStation == null || remoteStation.isEmpty) {
      setState(() {
        _running = false;
        _status = status;
        _coaches = coaches;
        _progress = '';
        _error =
            'Chart ne remote station ka code nahi diya. Guess nahi karunga — '
            'neeche se debug report copy karke bhejein.';
        _debugReport = _captureText();
      });
      return;
    }

    final List<String> missingCoaches = <String>[];
    int coachesRead = 0;

    // Coach by coach, one at a time, with a gap between calls.
    final List<ChartCoach> readable = readableCoaches(coaches,
        seeSleeper: _seeSleeper, seeFirstAc: _seeFirstAc);
    final List<String> skipped =
        skippedCoaches(coaches, seeSleeper: _seeSleeper) +
            skippedFirstAc(coaches, seeFirstAc: _seeFirstAc);

    for (int i = 0; i < readable.length; i++) {
      final ChartCoach coach = readable[i];
      setState(
        () => _progress =
            'Coach ${i + 1}/${readable.length} padha ja raha hai...',
      );
      final ChartAnswer coachAnswer = await _runner!.call(
        path: IrctcChartApi.coachCompositionPath,
        matchKey: '${coach.name}|${coach.cls}',
        timeout: const Duration(seconds: 20),
        body: <String, Object?>{
          'trainNo': train,
          'boardingStation': from,
          'remoteStation': remoteStation,
          'trainSourceStation': stops.first.code,
          'jDate': jDate,
          'coach': coach.name,
          'cls': coach.cls,
        },
      );
      if (coachAnswer.isBlocked) {
        _cooldown.start();
        missingCoaches.addAll(
          readable
              .skip(i)
              .map((ChartCoach c) => '${c.name} (403 se pehle rok diya)'),
        );
        break;
      }
      final Object? coachJson = coachAnswer.json;
      final Object? bdd =
          coachJson is Map<String, dynamic> ? coachJson['bdd'] : null;
      if (coachAnswer.isOk && bdd is List<dynamic> && bdd.isNotEmpty) {
        coachesRead++;
        // Show what we have now, without waiting for the whole train.
        setState(() {
          _coachesRead = coachesRead;
          _vacancies = _collectVacancies(
            coaches: readable,
            stops: stops,
            fromCode: from,
            toCode: to,
          );
        });
      } else {
        // No berth list means no data: never count it as zero vacant berths.
        missingCoaches.add(coach.name);
      }
    }

    final List<CoachVacancies> vacancies = _collectVacancies(
      coaches: coaches,
      stops: stops,
      fromCode: from,
      toCode: to,
    );

    setState(() {
      _running = false;
      _status = status;
      _coaches = coaches;
      _vacancies = vacancies;
      _coachesRead = coachesRead;
      _missingCoaches = missingCoaches;
      _skippedCoaches = skipped;
      _lastTrain = train;
      _lastFrom = from;
      _lastTo = to;
      _lastJDate = jDate;
      _lastRemote = remoteStation;
      _lastSource = stops.first.code;
      _lastStops = stops;
      _lastReadAt = DateTime.now();
      _readSeconds = DateTime.now().difference(startedAt).inSeconds;
      _progress = '';
      // Honest: the berth-level fields are still not verified, so no plan is
      // invented from the coach summary alone.
      _error =
          '$coachesRead me se ${coaches.length - skipped.length} dabbe padhe gaye. '
          '${missingCoaches.isEmpty ? '' : 'Dabba ${missingCoaches.join(', ')} ka data nahi mila. '}'
          'Chart ke andar berth-level fields abhi verify nahi hue. '
          'Neeche se debug report copy karke bhejein, phir main plan banaunga.';
      _debugReport = _captureText();
      if (originFromResponse != null && originFromResponse != origin) {
        _progress =
            'Origin date response me ${originFromResponse.toIso8601String().split('T').first} hai.';
      }
    });
  }

  /// Reads only the coaches that were missed, inside the same limits.
  Future<void> _readMissingCoaches() async {
    if (_running || _missingCoaches.isEmpty) {
      return;
    }
    if (!shouldStartLookup(
      cooldownActive: _cooldownBlocks,
      alreadyRunning: _running,
    )) {
      setState(() => _error = _cooldown.message);
      return;
    }

    final List<String> todo = _missingCoaches
        .where((String name) => _seeSleeper || !_skippedCoaches.contains(name))
        .toList(growable: false);
    if (todo.isEmpty) {
      return;
    }
    setState(() {
      _running = true;
      _crossCheckText = null;
      _progress = 'Baaki dabbe padhe ja rahe hain...';
    });

    final List<String> still = <String>[];
    int read = _coachesRead;
    for (int i = 0; i < todo.length; i++) {
      final String name = todo[i];
      setState(() => _progress =
          'Dabba $name padha ja raha hai (${i + 1}/${todo.length})...');
      String cls = '';
      for (final ChartCoach coach in _coaches) {
        if (coach.name == name) {
          cls = coach.cls;
          break;
        }
      }
      final ChartAnswer answer = await _runner!.call(
        path: IrctcChartApi.coachCompositionPath,
        matchKey: '$name|$cls',
        timeout: const Duration(seconds: 20),
        body: <String, Object?>{
          'trainNo': _lastTrain,
          'boardingStation': _lastFrom,
          'remoteStation': _lastRemote,
          'trainSourceStation': _lastSource,
          'jDate': _lastJDate,
          'coach': name,
          'cls': cls,
        },
      );
      if (answer.isBlocked) {
        _cooldown.start();
        still.addAll(
          todo.skip(i).map((String n) => '$n (403 se pehle rok diya)'),
        );
        break;
      }
      final Object? json = answer.json;
      final Object? bdd = json is Map<String, dynamic> ? json['bdd'] : null;
      if (answer.isOk && bdd is List<dynamic> && bdd.isNotEmpty) {
        read++;
      } else {
        still.add(name);
      }
    }

    final List<CoachVacancies> vacancies = _collectVacancies(
      coaches: _coaches,
      stops: _lastStops,
      fromCode: _lastFrom,
      toCode: _to.text.trim().toUpperCase(),
    );

    setState(() {
      _running = false;
      _progress = '';
      _coachesRead = read;
      _missingCoaches = still;
      _vacancies = vacancies;
    });
  }

  void _runCrossCheck() {
    final CrossCheckResult result = crossCheck(
      answers: _runner?.answers ?? const <ChartAnswer>[],
      route: _lastStops.map((StopTime s) => s.code).toList(),
      fromCode: _lastFrom,
      toCode: _lastTo,
      coaches: _coaches,
      shown: _vacancies,
      missingCoaches: _missingCoaches,
      plan: _currentGroup,
    );
    setState(() => _crossCheckText = result.text);
  }

  List<CoachVacancies> _collectVacancies({
    required List<ChartCoach> coaches,
    required List<StopTime> stops,
    required String fromCode,
    required String toCode,
  }) {
    final List<String> route = stops.map((StopTime s) => s.code).toList();
    final Set<String> halts = route.toSet();
    final Map<String, String> classByCoach = <String, String>{
      for (final ChartCoach coach in coaches) coach.name: coach.cls,
    };
    final List<CoachVacancies> out = <CoachVacancies>[];
    for (final ChartAnswer answer
        in _runner?.answers ?? const <ChartAnswer>[]) {
      final Object? json = answer.json;
      if (json is! Map<String, dynamic>) {
        continue;
      }
      final String coachName = json['coachName']?.toString() ?? '';
      final CoachBerths? parsed = BerthParser.parseCoach(
        json,
        halts: halts,
        classCode: classByCoach[coachName] ?? '',
      );
      if (parsed == null || parsed.berths.isEmpty) {
        continue;
      }
      final List<BerthRow> rows = <BerthRow>[];
      for (final Berth berth in parsed.berths) {
        final List<VacantSegment> segments = BerthParser.vacantWithin(
          berth,
          route: route,
          fromCode: fromCode,
          toCode: toCode,
        );
        if (segments.isNotEmpty) {
          rows.add(
              BerthRow(coachName: coachName, berth: berth, segments: segments));
        }
      }
      rows.sort((BerthRow a, BerthRow b) {
        if (a.coversWholeJourney != b.coversWholeJourney) {
          return a.coversWholeJourney ? -1 : 1;
        }
        return b.segments.length.compareTo(a.segments.length);
      });
      out.add(CoachVacancies(coachName: coachName, rows: rows));
    }
    return out;
  }

  /// The text the copy button puts on the clipboard: the old single string for
  /// one passenger, one line per passenger otherwise. Pure, so it can be tested.
  String planCopyText({
    required GroupPlan group,
    required List<StopTime> stops,
    required String fromCode,
    required String toCode,
    required String Function(String code) label,
    required bool singlePassengerText,
  }) {
    if (singlePassengerText) {
      return fullPlanText(
        stops: stops,
        fromCode: fromCode,
        toCode: toCode,
        vacancies: const <CoachVacancies>[],
        label: label,
      );
    }
    final StringBuffer buffer = StringBuffer('TTE ko dikhane ki list:');
    for (final PassengerPlan passenger in group.passengers) {
      final List<PlanStep> sitting =
          passenger.steps.where((PlanStep s) => s.isSitting).toList();
      if (sitting.isEmpty) {
        buffer.writeln('\n${passenger.label}  koi berth nahi mili');
        continue;
      }
      for (final PlanStep step in sitting) {
        buffer.writeln(
          '\n${passenger.label}  ${label(step.from)} se ${label(step.to)}  '
          'Dabba ${step.coachName} berth ${step.berthNo} (${step.typeName})',
        );
      }
    }
    for (final PassengerPlan passenger in group.passengers) {
      if (passenger.seated) {
        continue;
      }
      buffer.writeln(
        '\n${passenger.label} ko ${label(passenger.steps.first.from)} se '
        '${label(passenger.steps.last.to)} tak seat nahi mili',
      );
    }
    return buffer.toString();
  }

  /// The list to show a TTE, one line per passenger.
  String _tteList(GroupPlan group) {
    final StringBuffer buffer = StringBuffer('TTE ko dikhane ki list:');
    for (final PassengerPlan passenger in group.passengers) {
      final List<PlanStep> sitting =
          passenger.steps.where((PlanStep s) => s.isSitting).toList();
      if (sitting.isEmpty) {
        buffer.writeln('\n${passenger.label}  koi berth nahi mili');
        continue;
      }
      for (final PlanStep step in sitting) {
        buffer.writeln(
          '\n${passenger.label}  ${StationLabels.label(step.from)} se '
          '${StationLabels.label(step.to)}  Dabba ${step.coachName} '
          'berth ${step.berthNo} (${step.typeName})',
        );
      }
    }
    for (final PassengerPlan passenger in group.passengers) {
      if (passenger.seated) {
        continue;
      }
      final PlanStep first = passenger.steps.first;
      final PlanStep last = passenger.steps.last;
      buffer.writeln(
        '\n${passenger.label} ko ${StationLabels.label(first.from)} se '
        '${StationLabels.label(last.to)} tak seat nahi mili',
      );
    }
    return buffer.toString();
  }

  String _captureText() => buildSeatPlanReport(
        train: _train.text.trim(),
        from: _from.text.trim(),
        to: _to.text.trim(),
        date: _date.toIso8601String().split('T').first,
        log: _runner?.log ?? const <String>[],
        answers: _runner?.answers ?? const <ChartAnswer>[],
        timeouts: _runner?.timeouts ?? const <String>[],
        coachCount: _coaches
            .where((ChartCoach c) => _seeSleeper || c.cls.toUpperCase() != 'SL')
            .length,
        skippedCoaches: _skippedCoaches,
        skipped1a: skippedFirstAc(_coaches, seeFirstAc: _seeFirstAc),
        readSeconds: _readSeconds,
        pageTitle: _pageTitle,
        httpStatus: _error != null && _error!.contains('403') ? 403 : null,
        cooldownSecondsLeft:
            _cooldown.isActive ? _cooldown.minutesLeft * 60 : 0,
        passengerCount: _passengerCount,
        scheduleNote: _scheduleDebug,
      );

  Future<void> _copyDebug() async {
    final String text = _debugReport ?? _captureText();
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Debug report copy ho gayi')),
      );
    }
  }

  /// Saved trains come from the same on-device store the rest of the app uses.
  void _toggleSave() {
    final String number = _train.text.trim();
    if (number.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pehle train number daalein')),
      );
      return;
    }
    final LibraryState library = ref.read(libraryControllerProvider);
    final bool saved = library.favourites.any(
      (FavouriteTrain f) => f.number == number,
    );
    ref
        .read(libraryControllerProvider.notifier)
        .toggleFavourite(FavouriteTrain(number: number, name: number));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(saved ? 'Save hata diya' : 'Save ho gaya')),
    );
  }

  List<TimelineStop> _timelineRows() => buildTimeline(
        group: _currentGroup,
        vacanciesByStation: stationVacancies(
          stops: _lastStops,
          fromCode: _lastFrom,
          toCode: _to.text.trim().toUpperCase(),
          vacancies: _vacancies,
        ),
        stops: _visibleStops,
        vacancies: _vacancies,
        passedCodes: const <String>{},
        liveCode: _live?.currentStationCode,
      );

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final LibraryState library = ref.watch(libraryControllerProvider);
    final List<FavouriteTrain> saved = library.favourites;
    final bool isSaved = saved.any(
      (FavouriteTrain f) => f.number == _train.text.trim(),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Chart ke baad seat plan')),
      body: Stack(
        children: <Widget>[
          // The page lives here so its session is real; it stays behind the UI.
          Opacity(
            opacity: 0.01,
            child: SizedBox(
              height: 1,
              width: 1,
              child: WebViewWidget(controller: _web),
            ),
          ),
          ListView(
            padding: const EdgeInsets.all(16),
            children: <Widget>[
              if (saved.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: <Widget>[
                      for (final FavouriteTrain train in saved)
                        ActionChip(
                          label: Text('${train.number} ${train.name}'),
                          onPressed: () =>
                              setState(() => _train.text = train.number),
                        ),
                    ],
                  ),
                ),
              Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      controller: _train,
                      keyboardType: TextInputType.number,
                      onChanged: _trainChanged,
                      onSubmitted: (_) => _loadRoute(),
                      decoration: const InputDecoration(
                        labelText: 'Train number',
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _loadingRoute ? null : _loadRoute,
                    child: const Text('Route dekho'),
                  ),
                  IconButton(
                    tooltip: isSaved ? 'Save hatao' : 'Save karo',
                    onPressed: _toggleSave,
                    icon: Icon(isSaved ? Icons.star : Icons.star_border),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: _EndChip(
                              label: 'Kahan se',
                              code: _fromCode,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Badlo',
                            onPressed: _swapEnds,
                            icon: const Icon(Icons.swap_horiz),
                          ),
                          Expanded(
                            child: _EndChip(
                              label: 'Kahan tak',
                              code: _toCode,
                            ),
                          ),
                        ],
                      ),
                      if (_liveTried && _live == null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            'Live location abhi nahi mili.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      if (_live != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Row(
                            children: <Widget>[
                              const Icon(Icons.train, size: 16),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Train abhi yahan hai'
                                  '${_live!.delayMinutes > 0 ? ' · ${_live!.delayMinutes} min late' : ''}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ),
                              TextButton(
                                onPressed: _loadLive,
                                child: const Text('Refresh'),
                              ),
                            ],
                          ),
                        ),
                      if (_route != null) ...<Widget>[
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 320,
                          child: Column(
                            children: <Widget>[
                              Align(
                                alignment: Alignment.centerRight,
                                child: IconButton(
                                  tooltip: 'Poori screen',
                                  icon: const Icon(
                                    Icons.open_in_full,
                                    size: 18,
                                  ),
                                  onPressed: () => Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => TimelineFullscreen(
                                        rows: _timelineRows(),
                                        trainNumber: _train.text.trim(),
                                        onPick: _tapStation,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Expanded(
                                child: SingleChildScrollView(
                                  child: RouteTimeline(
                                    rows: _timelineRows(),
                                    label: StationLabels.label,
                                    onTap: _tapStation,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (_loadingRoute)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: LinearProgressIndicator(),
                        ),
                      if (_route != null) ...<Widget>[
                        const SizedBox(height: 8),
                        TextField(
                          controller: _stationFilter,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            hintText: 'Station dhoondein (naam ya code)',
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 220,
                          child: ListView.builder(
                            itemCount: _visibleStops.length,
                            itemBuilder: (BuildContext context, int index) {
                              final StopTime stop = _visibleStops[index];
                              final bool isFrom = _fromCode == stop.code;
                              final bool selectable = _fromCode == null ||
                                  isFrom ||
                                  RoutePicker.canBeDestination(
                                    _route!,
                                    _fromCode,
                                    stop.code,
                                  );
                              final int liveAt = _liveIndex;
                              final bool isLiveRow = liveAt == index;
                              final bool passed = liveAt >= 0 &&
                                  index < liveAt &&
                                  _live?.meta.kind == DataKind.live;
                              final bool isNext =
                                  _live?.nextStationCode == stop.code;
                              return ListTile(
                                dense: true,
                                enabled: selectable && !passed,
                                selected: isFrom || _toCode == stop.code,
                                leading: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .primaryContainer,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    stop.code,
                                    style:
                                        Theme.of(context).textTheme.labelSmall,
                                  ),
                                ),
                                title: Text(
                                  StationLabels.label(stop.code),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(
                                  '${formatClock(stop.arrival)} / '
                                  '${formatClock(stop.departure)}  ·  day ${stop.day}'
                                  '${passed ? '  ·  nikal gayi' : ''}'
                                  '${isNext ? '  ·  Agla station' : ''}'
                                  '${isLiveRow && _liveIsAfter ? '  ·  yahan ke baad' : ''}',
                                ),
                                trailing: isLiveRow
                                    ? const Icon(Icons.train, size: 18)
                                    : null,
                                onTap: selectable && !passed
                                    ? () => _tapStation(stop.code)
                                    : null,
                              );
                            },
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: <Widget>[
                  ChoiceChip(
                    label: const Text('Aaj'),
                    selected: _isSameDay(_date, DateTime.now()),
                    onSelected: (_) => setState(() => _date = DateTime.now()),
                  ),
                  ChoiceChip(
                    label: const Text('Kal'),
                    selected: _isSameDay(
                      _date,
                      DateTime.now().add(const Duration(days: 1)),
                    ),
                    onSelected: (_) => setState(
                      () => _date = DateTime.now().add(const Duration(days: 1)),
                    ),
                  ),
                  ChoiceChip(
                    label: const Text('Parso'),
                    selected: _isSameDay(
                      _date,
                      DateTime.now().add(const Duration(days: 2)),
                    ),
                    onSelected: (_) => setState(
                      () => _date = DateTime.now().add(const Duration(days: 2)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextButton.icon(
                onPressed: _running
                    ? null
                    : () {
                        // Break the ten-minute cache and fetch again.
                        setState(() => _forceRefresh = true);
                        _run();
                      },
                icon: const Icon(Icons.refresh),
                label: const Text('Dobara check karo'),
              ),
              FilledButton(
                onPressed: _running ? null : _run,
                child: Text(_running ? 'Ruk jayein...' : 'Seat plan dikhao'),
              ),
              if (_running) ...<Widget>[
                const SizedBox(height: 12),
                const LinearProgressIndicator(),
                const SizedBox(height: 6),
                Text(_progress, style: theme.textTheme.bodySmall),
              ],
              if (_error != null &&
                  _error!.contains('jawab nahi diya')) ...<Widget>[
                TextButton.icon(
                  onPressed: _running
                      ? null
                      : () {
                          setState(() => _forceRefresh = true);
                          _run();
                        },
                  icon: const Icon(Icons.refresh),
                  label: const Text('Dobara try karo'),
                ),
              ],
              TextButton.icon(
                onPressed: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => IrctcWebChartScreen(
                        trainNumber: _train.text.trim(),
                      ),
                    ),
                  );
                  if (!mounted) {
                    return;
                  }
                  // The page has to be loaded again; the cool-down stays.
                  setState(() => _pageReady = false);
                  await _web.loadRequest(
                    Uri.parse('https://www.irctc.co.in/online-charts/'),
                  );
                },
                icon: const Icon(Icons.public),
                label: const Text('IRCTC page dekho'),
              ),
              if (_error != null) ...<Widget>[
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Text(_error!, style: theme.textTheme.bodyMedium),
                  ),
                ),
                TextButton.icon(
                  onPressed: _copyDebug,
                  icon: const Icon(Icons.copy_all_outlined),
                  label: const Text('Debug report copy karo'),
                ),
              ],
              if (_status != null) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  _status!.prepared == ChartPrepared.prepared
                      ? 'Chart bana hua hai.'
                      : 'Chart ka status: ${_status!.prepared.name}',
                  style: theme.textTheme.titleMedium,
                ),
                if (_coaches.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 8),
                  Text(
                    '${_coaches.length} coach mile',
                    style: theme.textTheme.bodySmall,
                  ),
                  for (final ChartCoach coach in _coaches)
                    ListTile(
                      dense: true,
                      title: Text('${coach.name} ${coach.cls}'),
                      subtitle: Text(
                        'Khali berth: ${coach.vacantBerths ?? 'pata nahi'}',
                      ),
                    ),
                ],
                TextButton.icon(
                  onPressed: _copyDebug,
                  icon: const Icon(Icons.copy_all_outlined),
                  label: const Text('Debug report copy karo'),
                ),
              ],
              SwitchListTile(
                value: _seeFirstAc,
                onChanged: (bool v) => setState(() => _seeFirstAc = v),
                title: const Text('First AC (1A) bhi padho'),
                dense: true,
              ),
              SwitchListTile(
                value: _seeSleeper,
                onChanged: (bool value) => setState(() => _seeSleeper = value),
                title: const Text('Sleeper bhi dekho'),
                subtitle: const Text('Band ho to SL dabbe nahi padhe jaate'),
                dense: true,
              ),
              if (!_seeFirstAc && _skippedCoaches.isNotEmpty)
                Text(
                  '1A dabbe nahi padhe (switch se chalu karo)',
                  style: theme.textTheme.bodySmall,
                ),
              if (_skippedCoaches.isNotEmpty)
                Text(
                  'Sleeper (SL) nahi dekha',
                  style: theme.textTheme.bodySmall,
                ),
              if (_coaches.isNotEmpty) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  '$_coachesRead me se ${_coaches.length} dabbe padhe gaye',
                  style: theme.textTheme.bodyMedium,
                ),
                if (_missingCoaches.isNotEmpty)
                  Text(
                    'Dabba ${_missingCoaches.join(', ')} ka data nahi mila',
                    style: theme.textTheme.bodySmall,
                  ),
                if (_missingCoaches.isNotEmpty)
                  TextButton.icon(
                    onPressed: _running ? null : _readMissingCoaches,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Baaki dabbe dobara padho'),
                  ),
              ],
              if (_vacancies.isNotEmpty) ...<Widget>[
                const SizedBox(height: 12),
                FilledButton.tonalIcon(
                  onPressed: _running ? null : _runCrossCheck,
                  icon: const Icon(Icons.fact_check_outlined),
                  label: const Text('Cross-check karo'),
                ),
                if (_crossCheckText != null)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: SelectableText(_crossCheckText!),
                    ),
                  ),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Text('Passengers', style: theme.textTheme.bodyMedium),
                    const Spacer(),
                    IconButton(
                      onPressed: _passengerCount > 1
                          ? () => setState(() {
                                _passengerCount--;
                                _crossCheckText = null;
                              })
                          : null,
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                    Text('$_passengerCount'),
                    IconButton(
                      onPressed: _passengerCount < 6
                          ? () => setState(() {
                                _passengerCount++;
                                _crossCheckText = null;
                              })
                          : null,
                      icon: const Icon(Icons.add_circle_outline),
                    ),
                  ],
                ),
                SwitchListTile(
                  value: _sitTogether,
                  onChanged: (bool v) => setState(() {
                    _sitTogether = v;
                    _crossCheckText = null;
                  }),
                  title: const Text('Saath baithna hai'),
                  dense: true,
                ),
              ],
              if (_vacancies.isNotEmpty) ...<Widget>[
                const SizedBox(height: 12),
                Text('Plan', style: theme.textTheme.titleMedium),
                Builder(
                  builder: (BuildContext context) {
                    final GroupPlan group = _currentGroup;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Sab milakar baithne ka samay: '
                          '${group.passengers.fold<int>(0, (int a, PassengerPlan p) => a + p.sittingMinutes)} min',
                          style: theme.textTheme.bodySmall,
                        ),
                        for (final PassengerPlan p in group.passengers)
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(10),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    p.label,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  for (final PlanStep step in p.steps
                                      .where((PlanStep s) => s.isSitting))
                                    Text(
                                      '${StationLabels.label(step.from)} se '
                                      '${StationLabels.label(step.to)}  '
                                      '${step.isSitting ? 'Dabba ${step.coachName}, berth ${step.berthNo} (${step.typeName})' : 'Khade rehna'}'
                                      '${step.km == null ? '' : '   ${step.km} km'}'
                                      '${step.minutes == null ? '' : ', ${step.minutes} min'}',
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  Text(
                                    'baitha ${p.sittingMinutes} min, '
                                    'khada ${p.standingMinutes} min',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        if (group.seatedCount < group.passengers.length)
                          Text(
                            '${group.passengers.firstWhere((PassengerPlan p) => !p.seated).label} ko '
                            'seat nahi mili',
                            style: theme.textTheme.bodySmall,
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 6),
                Text(
                  _passengerCount > 1
                      ? _tteList(_currentGroup)
                      : fullPlanText(
                          stops: _lastStops,
                          fromCode: _lastFrom,
                          toCode: _to.text.trim().toUpperCase(),
                          vacancies: _vacancies,
                          label: StationLabels.label,
                        ),
                  style: theme.textTheme.bodyMedium,
                ),
                if (_lastStops.any((StopTime s) => s.lat != null))
                  TextButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => RouteMapScreen(stops: _lastStops),
                      ),
                    ),
                    icon: const Icon(Icons.map_outlined),
                    label: const Text('Map par dekho'),
                  ),
                TextButton.icon(
                  onPressed: () async {
                    final ScaffoldMessengerState messenger =
                        ScaffoldMessenger.of(context);
                    await Clipboard.setData(
                      ClipboardData(
                        text: planCopyText(
                          group: _currentGroup,
                          stops: _lastStops,
                          fromCode: _lastFrom,
                          toCode: _to.text.trim().toUpperCase(),
                          label: StationLabels.label,
                          singlePassengerText: _passengerCount == 1,
                        ),
                      ),
                    );
                    messenger.showSnackBar(
                      const SnackBar(content: Text('Plan copy ho gaya')),
                    );
                  },
                  icon: const Icon(Icons.copy_all_outlined),
                  label: const Text('Plan copy karo'),
                ),
                if (_lastReadAt != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      readTimeLine(_lastReadAt!),
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
              ],
              if (_vacancies.isNotEmpty) ...<Widget>[
                const SizedBox(height: 12),
                Text('Berth list', style: theme.textTheme.titleMedium),
                for (final CoachVacancies coach in _vacancies)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text('Dabba ${coach.coachName}'),
                          for (final BerthRow row in coach.rows.take(10))
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                berthListLine(
                                    row, _lastStops, StationLabels.label),
                                style: theme.textTheme.bodySmall,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
              if (_planText != null) ...<Widget>[
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Text(_planText!),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              Text(
                'Ye sirf chart ke hisab se andaza hai, chart badalta rehta hai. '
                'Is app se ticket book nahi hota. Berth tabhi use karo jab uska '
                'valid ticket ho ya TTE ne diya ho. Bina valid ticket safar karna jurm hai.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              const SelectableText('www.irctc.co.in'),
            ],
          ),
        ],
      ),
    );
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

/// One end of the journey: shows the chosen station code, or a hint.
class _EndChip extends StatelessWidget {
  const _EndChip({required this.label, this.code});

  final String label;
  final String? code;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        border: Border.all(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(label, style: theme.textTheme.labelSmall),
          Text(
            code == null ? '—' : StationLabels.label(code!),
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// The text the copy button puts on the clipboard: the old single passenger
/// string, or one labelled line per passenger. Pure, so it can be tested.
String planCopyText({
  required GroupPlan group,
  required List<StopTime> stops,
  required String fromCode,
  required String toCode,
  required String Function(String code) label,
  required bool singlePassengerText,
}) {
  if (singlePassengerText) {
    return fullPlanText(
      stops: stops,
      fromCode: fromCode,
      toCode: toCode,
      vacancies: const <CoachVacancies>[],
      label: label,
    );
  }
  final StringBuffer buffer = StringBuffer('TTE ko dikhane ki list:');
  for (final PassengerPlan passenger in group.passengers) {
    final List<PlanStep> sitting =
        passenger.steps.where((PlanStep s) => s.isSitting).toList();
    if (sitting.isEmpty) {
      buffer.writeln('\n${passenger.label}  koi berth nahi mili');
      continue;
    }
    for (final PlanStep step in sitting) {
      buffer.writeln(
        '\n${passenger.label}  ${label(step.from)} se ${label(step.to)}  '
        'Dabba ${step.coachName} berth ${step.berthNo} (${step.typeName})',
      );
    }
  }
  for (final PassengerPlan passenger in group.passengers) {
    if (passenger.seated) {
      continue;
    }
    buffer.writeln(
      '\n${passenger.label} ko ${label(passenger.steps.first.from)} se '
      '${label(passenger.steps.last.to)} tak seat nahi mili',
    );
  }
  return buffer.toString();
}
