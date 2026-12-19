/// Works out when a journey reminder should fire.
///
/// Pure functions only: no plugin, no clock of its own. That keeps the one part
/// with real logic testable, and keeps the notification plugin a thin wrapper.
class ReminderPlanner {
  const ReminderPlanner._();

  /// Minutes before departure that a user can choose.
  static const List<int> leadMinutesOptions = <int>[15, 30, 60, 120];

  /// When to fire, or null when that moment has already passed.
  ///
  /// A reminder in the past is never scheduled: the phone would either drop it
  /// silently or fire it immediately, and both are worse than saying nothing.
  static DateTime? reminderTime({
    required DateTime departure,
    required int leadMinutes,
    required DateTime now,
  }) {
    final DateTime remindAt = departure.subtract(
      Duration(minutes: leadMinutes),
    );
    return remindAt.isAfter(now) ? remindAt : null;
  }

  /// The departure moment for a train, given the stop's `HH:mm` and the date the
  /// journey starts. A time that is earlier than the journey start's own time is
  /// on the next day, which is how overnight trains are written in the source.
  static DateTime? departureMoment({
    required String? departureTime,
    required DateTime journeyDate,
  }) {
    if (departureTime == null) {
      return null;
    }
    final List<String> parts = departureTime.split(':');
    if (parts.length != 2) {
      return null;
    }
    final int? hour = int.tryParse(parts[0]);
    final int? minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) {
      return null;
    }
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) {
      return null;
    }
    return DateTime(
      journeyDate.year,
      journeyDate.month,
      journeyDate.day,
      hour,
      minute,
    );
  }
}
