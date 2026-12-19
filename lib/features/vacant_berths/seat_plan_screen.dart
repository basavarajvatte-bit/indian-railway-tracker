import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../core/errors/app_failure.dart';
import '../../providers/app_providers.dart';
import '../../core/library/favourite_train.dart';
import '../../core/library/library_state.dart';
import '../../providers/library_controller.dart';
import '../../repositories/train_repository.dart';
import '../../services/api_client.dart';
import 'capture_script.dart';
import 'chart_coaches.dart';
import 'chart_runner.dart';
import 'chart_status.dart';
import 'irctc_chart_api.dart';
import 'journey_planner.dart';
import 'schedule_fallback.dart';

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
  DateTime _date = DateTime.now();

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
          onPageFinished: (String url) async {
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
        return stops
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

    setState(() {
      _running = true;
      _error = null;
      _status = null;
      _coaches = const <ChartCoach>[];
      _planText = null;
      _debugReport = null;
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

    final ChartAnswer composition = await _runner!.call(
      path: IrctcChartApi.trainCompositionPath,
      body: <String, Object?>{
        'trainNo': train,
        'jDate': jDate,
        'boardingStation': from,
      },
    );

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

    final ChartStatus status = ChartStatus.parse(composition.json);
    final List<ChartCoach> coaches = ChartCoaches.parse(composition.json);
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

    // Coach by coach, one at a time, with a gap between calls.
    for (int i = 0; i < coaches.length; i++) {
      final ChartCoach coach = coaches[i];
      setState(
        () =>
            _progress = 'Coach ${i + 1}/${coaches.length} padha ja raha hai...',
      );
      await _runner!.call(
        path: IrctcChartApi.coachCompositionPath,
        body: <String, Object?>{
          'trainNo': train,
          'boardingStation': from,
          'remoteStation': from,
          'trainSourceStation': stops.first.code,
          'jDate': jDate,
          'coach': coach.name,
          'cls': coach.cls,
        },
      );
      await Future<void>.delayed(const Duration(seconds: 2));
    }

    setState(() {
      _running = false;
      _status = status;
      _coaches = coaches;
      _progress = '';
      // Honest: the berth-level fields are still not verified, so no plan is
      // invented from the coach summary alone.
      _error = 'Chart ke andar berth-level fields abhi verify nahi hue. '
          'Neeche se debug report copy karke bhejein, phir main plan banaunga.';
      _debugReport = _captureText();
      if (originFromResponse != null && originFromResponse != origin) {
        _progress =
            'Origin date response me ${originFromResponse.toIso8601String().split('T').first} hai.';
      }
    });
  }

  String _captureText() {
    final StringBuffer buffer = StringBuffer()
      ..writeln('RailPath seat-plan debug')
      ..writeln('train: ${_train.text.trim()}')
      ..writeln('from: ${_from.text.trim()}')
      ..writeln('to: ${_to.text.trim()}')
      ..writeln('date: ${_date.toIso8601String().split('T').first}')
      ..writeln('steps:');
    if (_scheduleDebug != null) {
      buffer.writeln('  $_scheduleDebug');
    }
    for (final String line in _runner?.log ?? const <String>[]) {
      buffer.writeln('  $line');
    }

    final List<ChartAnswer> answers = _runner?.answers ?? const <ChartAnswer>[];
    final int ok = answers.where((ChartAnswer a) => a.isOk).length;
    final List<String> timeouts = answers
        .where((ChartAnswer a) => a.timedOut)
        .map((ChartAnswer a) => a.path)
        .toList();
    buffer
      ..writeln('coaches answered: $ok of ${_coaches.length}')
      ..writeln('timeouts: ${timeouts.isEmpty ? 'none' : timeouts.join(', ')}');

    // Field names and counts from the first successful coach answer. No values.
    for (final ChartAnswer answer in answers) {
      if (!answer.isOk) {
        continue;
      }
      final Object? json = answer.json;
      if (json is Map<String, dynamic>) {
        buffer.writeln('first good coach: ${answer.path}');
        buffer.writeln('  top fields: ${json.keys.join(', ')}');
        for (final MapEntry<String, dynamic> entry in json.entries) {
          final Object? value = entry.value;
          if (value is List<dynamic>) {
            buffer.writeln('  ${entry.key}: ${value.length} items');
            _writeShape(
                buffer, value.isNotEmpty ? value.first : null, entry.key, 0);
          }
        }
      }
      break;
    }
    return buffer.toString();
  }

  /// Field names only, five levels down the first item of each array.
  void _writeShape(
      StringBuffer buffer, Object? node, String prefix, int depth) {
    if (node == null || depth > 5) {
      return;
    }
    if (node is List<dynamic>) {
      if (node.isNotEmpty) {
        _writeShape(buffer, node.first, '$prefix[0]', depth + 1);
      }
      return;
    }
    if (node is! Map<String, dynamic>) {
      return;
    }
    for (final MapEntry<String, dynamic> entry in node.entries) {
      final String path = '$prefix.${entry.key}';
      buffer.writeln('    $path');
      final Object? value = entry.value;
      if (value is List<dynamic> || value is Map<String, dynamic>) {
        _writeShape(buffer, value, path, depth + 1);
      }
    }
  }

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
                      decoration: const InputDecoration(
                        labelText: 'Train number',
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: isSaved ? 'Save hatao' : 'Save karo',
                    onPressed: _toggleSave,
                    icon: Icon(isSaved ? Icons.star : Icons.star_border),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      controller: _from,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(labelText: 'Kahan se'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _to,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(labelText: 'Kahan tak'),
                    ),
                  ),
                ],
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
