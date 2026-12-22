import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/features/vacant_berths/irctc_cooldown.dart';

void main() {
  test('an active cool-down means the lookup does not start', () {
    expect(
      shouldStartLookup(cooldownActive: true, alreadyRunning: false),
      isFalse,
    );
    expect(
      shouldStartLookup(cooldownActive: false, alreadyRunning: false),
      isTrue,
    );
    expect(
      shouldStartLookup(cooldownActive: false, alreadyRunning: true),
      isFalse,
    );
  });

  test('a refusal in the middle of the coach list stops the loop', () {
    expect(
      shouldStopCoachLoop(
        blocked: true,
        timedOut: false,
        coachesRead: 3,
        coachesPlanned: 10,
      ),
      isTrue,
      reason: 'a 403 must stop the remaining calls',
    );
  });

  test('a timeout only ends that one coach, the loop carries on', () {
    expect(
      shouldStopCoachLoop(
        blocked: false,
        timedOut: true,
        coachesRead: 3,
        coachesPlanned: 10,
      ),
      isFalse,
    );
  });

  test('the loop stops when every planned coach has been read', () {
    expect(
      shouldStopCoachLoop(
        blocked: false,
        timedOut: false,
        coachesRead: 10,
        coachesPlanned: 10,
      ),
      isTrue,
    );
  });

  test('nothing starts before the stored cool-down has been read', () {
    // While loading, the screen treats the cool-down as active.
    expect(
      shouldStartLookup(cooldownActive: true, alreadyRunning: false),
      isFalse,
    );
  });
}
