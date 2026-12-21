/// How long the app stays quiet after IRCTC says no.
///
/// A 403 or 401 is a refusal, not a hiccup: the app does not retry it and does
/// not try again for five minutes. Nothing about the request is changed.
const Duration kIrctcCooldown = Duration(minutes: 5);

class IrctcCooldown {
  IrctcCooldown({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  DateTime? _until;

  /// Starts the cool-down from now.
  void start() => _until = _clock().add(kIrctcCooldown);

  /// Clears it, for a test or for a fresh app start.
  void clear() => _until = null;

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
