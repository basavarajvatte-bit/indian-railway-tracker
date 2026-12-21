import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/features/vacant_berths/chart_runner.dart';
import 'package:railpath/features/vacant_berths/irctc_cooldown.dart';

void main() {
  test('a 403 is a refusal and is never retried', () {
    const ChartAnswer refused = ChartAnswer(
      path: '/online-charts/api/trainComposition',
      status: 403,
      body: 'Access Denied',
    );
    expect(refused.isBlocked, isTrue);
    expect(refused.isOk, isFalse);
    expect(refused.timedOut, isFalse);
  });

  test('the cool-down blocks for five minutes and then allows again', () {
    DateTime now = DateTime(2026, 12, 21, 9);
    final IrctcCooldown cooldown = IrctcCooldown(clock: () => now);

    expect(cooldown.isActive, isFalse);
    cooldown.start();
    expect(cooldown.isActive, isTrue);
    expect(cooldown.minutesLeft, 5);

    now = now.add(const Duration(minutes: 4, seconds: 30));
    expect(cooldown.isActive, isTrue);
    expect(cooldown.minutesLeft, 1);

    now = now.add(const Duration(seconds: 31));
    expect(cooldown.isActive, isFalse);
    expect(cooldown.minutesLeft, 0);
  });

  test('the message says how long to wait', () {
    DateTime now = DateTime(2026, 12, 21, 9);
    final IrctcCooldown cooldown = IrctcCooldown(clock: () => now);
    cooldown.start();
    now = now.add(const Duration(minutes: 2));
    expect(cooldown.message, contains('3 minute'));
    expect(cooldown.message, contains('Baar-baar na dabayein'));
  });

  test('the cool-down survives a restart through the stored value', () {
    String stored = '';
    DateTime now = DateTime(2026, 12, 21, 9);
    final IrctcCooldown first = IrctcCooldown(
      clock: () => now,
      save: (String v) => stored = v,
      load: () => stored,
    );
    first.start();

    // A fresh instance, as if the app was opened again.
    final IrctcCooldown second = IrctcCooldown(
      clock: () => now,
      save: (String v) => stored = v,
      load: () => stored,
    );
    expect(second.isActive, isTrue);

    now = now.add(const Duration(minutes: 6));
    expect(second.isActive, isFalse);
  });

  test('the report carries the title, the status and the cool-down', () {
    final String lines = reportRefusalLines(
      pageTitle: 'Access Denied',
      httpStatus: 403,
      cooldownSecondsLeft: 240,
    );
    expect(lines, contains('page title: Access Denied'));
    expect(lines, contains('http status: 403'));
    expect(lines, contains('cooldown: 240 s left'));
  });
}
