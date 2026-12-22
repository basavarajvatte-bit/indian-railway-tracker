/// How long the app stays quiet after IRCTC says no.
///
/// A 403 or 401 is a refusal, not a hiccup: the app does not retry it and does
/// not try again for five minutes. Nothing about the request is changed.
const Duration kIrctcCooldown = Duration(minutes: 5);

/// Where the cool-down's end time is kept between app starts.
const String kCooldownKey = 'irctc_cooldown_until';

class IrctcCooldown {
  IrctcCooldown({
    DateTime Function()? clock,
    void Function(String value)? save,
    String? Function()? load,
  })  : _clock = clock ?? DateTime.now,
        _save = save,
        _load = load {
    // A cool-down survives closing the app, so opening it again does not reset
    // the wait.
    final String? stored = _load?.call();
    if (stored != null) {
      _until = DateTime.tryParse(stored);
    }
  }

  final DateTime Function() _clock;
  final void Function(String value)? _save;
  final String? Function()? _load;
  DateTime? _until;

  /// Starts the cool-down from now.
  void start() {
    _until = _clock().add(kIrctcCooldown);
    _save?.call(_until!.toIso8601String());
  }

  /// Clears it, for a test or for a fresh app start.
  void clear() {
    _until = null;
    _save?.call('');
  }

  bool get isActive {
    final DateTime? until = _until;
    return until != null && _clock().isBefore(until);
  }

  /// Whole minutes left, rounded up, or zero.
  int get minutesLeft {
    final DateTime? until = _until;
    if (until == null) {
      return 0;
    }
    final int seconds = until.difference(_clock()).inSeconds;
    if (seconds <= 0) {
      return 0;
    }
    return (seconds / 60).ceil();
  }

  /// What the screen says while it waits.
  String get message =>
      'IRCTC ne request roki hai (403). $minutesLeft minute baad dobara '
      'try karein. Baar-baar na dabayein.';
}

/// The lines the debug report adds about a refusal. Values are a page title and
/// a status code, nothing personal.
String reportRefusalLines({
  String? pageTitle,
  int? httpStatus,
  int cooldownSecondsLeft = 0,
}) {
  final StringBuffer buffer = StringBuffer();
  if (pageTitle != null) {
    buffer.writeln('page title: ${pageTitle.trim()}');
  }
  if (httpStatus != null) {
    buffer.writeln('http status: $httpStatus');
  }
  if (cooldownSecondsLeft > 0) {
    buffer.writeln('cooldown: $cooldownSecondsLeft s left');
  }
  return buffer.toString();
}

/// Whether a lookup may start at all. A cool-down blocks it before any request
/// is made.
bool shouldStartLookup({
  required bool cooldownActive,
  required bool alreadyRunning,
}) =>
    !cooldownActive && !alreadyRunning;

/// Whether the coach loop must stop now. A refusal stops it immediately; a
/// timeout only ends the single coach that timed out.
bool shouldStopCoachLoop({
  required bool blocked,
  required bool timedOut,
  required int coachesRead,
  required int coachesPlanned,
}) {
  if (blocked) {
    return true;
  }
  if (timedOut) {
    return false;
  }
  return coachesRead >= coachesPlanned;
}
