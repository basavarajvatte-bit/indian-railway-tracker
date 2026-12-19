import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/services/reminder_planner.dart';

void main() {
  group('reminderTime', () {
    test('fires the chosen number of minutes before departure', () {
      final DateTime departure = DateTime(2026, 12, 20, 17, 0);
      final DateTime now = DateTime(2026, 12, 20, 9, 0);

      final DateTime? at = ReminderPlanner.reminderTime(
        departure: departure,
        leadMinutes: 30,
        now: now,
      );

      expect(at, DateTime(2026, 12, 20, 16, 30));
    });

    test('refuses a moment that has already passed', () {
      final DateTime departure = DateTime(2026, 12, 20, 17, 0);
      final DateTime now = DateTime(2026, 12, 20, 16, 45);

      expect(
        ReminderPlanner.reminderTime(
          departure: departure,
          leadMinutes: 30,
          now: now,
        ),
        isNull,
        reason: 'a reminder in the past is never scheduled',
      );
    });

    test('refuses a moment exactly now', () {
      final DateTime departure = DateTime(2026, 12, 20, 17, 0);
      final DateTime now = DateTime(2026, 12, 20, 16, 30);

      expect(
        ReminderPlanner.reminderTime(
          departure: departure,
          leadMinutes: 30,
          now: now,
        ),
        isNull,
      );
    });
  });

  group('departureMoment', () {
    test('builds a moment from HH:mm and the journey date', () {
      final DateTime? moment = ReminderPlanner.departureMoment(
        departureTime: '17:00',
        journeyDate: DateTime(2026, 12, 20),
      );
      expect(moment, DateTime(2026, 12, 20, 17, 0));
    });

    test('returns null for a missing time, which the origin can have', () {
      expect(
        ReminderPlanner.departureMoment(
          departureTime: null,
          journeyDate: DateTime(2026, 12, 20),
        ),
        isNull,
      );
    });

    test('returns null for nonsense rather than guessing a time', () {
      for (final String bad in <String>[
        '',
        'abc',
        '25:00',
        '12:70',
        '17',
        '1:2:3',
      ]) {
        expect(
          ReminderPlanner.departureMoment(
            departureTime: bad,
            journeyDate: DateTime(2026, 12, 20),
          ),
          isNull,
          reason: 'input was "$bad"',
        );
      }
    });
  });

  test('the lead-time choices are sane and ordered', () {
    expect(ReminderPlanner.leadMinutesOptions, isNotEmpty);
    const List<int> options = ReminderPlanner.leadMinutesOptions;
    for (int i = 1; i < options.length; i++) {
      expect(options[i], greaterThan(options[i - 1]));
    }
    expect(options.first, greaterThan(0));
  });
}
