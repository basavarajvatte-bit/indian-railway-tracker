import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Thin wrapper over the notification plugin.
///
/// It schedules only what it is told to schedule, and returns a bool instead of
/// throwing when the user has refused notifications: a refused permission is a
/// choice, not an error.
class NotificationService {
  NotificationService({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _ready = false;

  static const String _channelId = 'journey_reminders';
  static const String _channelName = 'Journey reminders';
  static const String _channelDescription =
      'Reminders before a saved train departs.';

  Future<void> init() async {
    if (_ready) {
      return;
    }
    tz_data.initializeTimeZones();
    // The IANA zone name would need another plugin, and the one that provides it
    // does not build with the current Flutter Gradle setup. Picking a location
    // whose current offset matches the device's is enough: it only decides how a
    // wall-clock time maps to an instant, and India has no daylight saving.
    tz.setLocalLocation(_locationForOffset(DateTime.now().timeZoneOffset));

    const AndroidInitializationSettings android = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const InitializationSettings settings = InitializationSettings(
      android: android,
    );
    await _plugin.initialize(settings);
    _ready = true;
  }

  /// True when notifications may be shown.
  Future<bool> requestPermission() async {
    await init();
    if (!Platform.isAndroid) {
      return false;
    }
    final AndroidFlutterLocalNotificationsPlugin? android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android == null) {
      return false;
    }
    final bool? granted = await android.requestNotificationsPermission();
    return granted ?? false;
  }

  Future<bool> areEnabled() async {
    await init();
    if (!Platform.isAndroid) {
      return false;
    }
    final AndroidFlutterLocalNotificationsPlugin? android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.areNotificationsEnabled() ?? false;
  }

  /// A timezone location whose current offset matches [offset], so a wall-clock
  /// reminder lands at the right instant on this device.
  static tz.Location _locationForOffset(Duration offset) {
    final int target = offset.inMilliseconds;
    for (final tz.Location location in tz.timeZoneDatabase.locations.values) {
      if (location.currentTimeZone.offset == target) {
        return location;
      }
    }
    return tz.UTC;
  }

  Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required DateTime at,
  }) async {
    await init();
    await _plugin.zonedSchedule(
      id,
      title,
      body,
      tz.TZDateTime.from(at, tz.local),
      const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: _channelDescription,
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  Future<void> cancel(int id) async {
    await init();
    await _plugin.cancel(id);
  }

  Future<void> cancelAll() async {
    await init();
    await _plugin.cancelAll();
  }
}
