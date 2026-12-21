/// Clock times are stored as 24 hour "HH:mm" everywhere inside the app and are
/// shown as 12 hour AM/PM. The phone's own 24 hour setting is ignored on
/// purpose, so the app reads the same on every phone.
String formatClock(String? value) {
  if (value == null) {
    return '--:--';
  }
  final String text = value.trim();
  final List<String> parts = text.split(':');
  if (parts.length != 2) {
    return '--:--';
  }
  final int? hour = int.tryParse(parts[0]);
  final int? minute = int.tryParse(parts[1]);
  if (hour == null || minute == null) {
    return '--:--';
  }
  if (hour < 0 || hour > 23 || minute < 0 || minute > 59) {
    return '--:--';
  }
  final String suffix = hour < 12 ? 'AM' : 'PM';
  int shown = hour % 12;
  if (shown == 0) {
    shown = 12;
  }
  final String mm = minute.toString().padLeft(2, '0');
  return '$shown:$mm $suffix';
}

/// The same, for a full date and time.
String formatDateTime12(DateTime at) {
  final DateTime local = at.toLocal();
  final String hh = local.hour.toString().padLeft(2, '0');
  final String mm = local.minute.toString().padLeft(2, '0');
  final String dd = local.day.toString().padLeft(2, '0');
  final String mo = local.month.toString().padLeft(2, '0');
  return '${formatClock('$hh:$mm')} · $dd-$mo-${local.year}';
}
