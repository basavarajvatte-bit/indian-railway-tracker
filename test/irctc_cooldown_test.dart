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
}
