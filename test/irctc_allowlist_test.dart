import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/features/vacant_berths/irctc_allowlist.dart';

void main() {
  test('the chart and schedule paths are allowed', () {
    expect(
      IrctcAllowlist.rejectionReason(
        Uri.parse('https://www.irctc.co.in/online-charts/'),
      ),
      isNull,
    );
    expect(
      IrctcAllowlist.rejectionReason(
        Uri.parse('https://www.irctc.co.in/online-charts/api/trainComposition'),
      ),
      isNull,
    );
    expect(
      IrctcAllowlist.rejectionReason(
        Uri.parse('https://www.irctc.co.in/online-charts/api/coachComposition'),
      ),
      isNull,
    );
    expect(
      IrctcAllowlist.rejectionReason(
        Uri.parse('https://www.irctc.co.in/online-charts/api/vacantBerth'),
      ),
      isNull,
    );
  });

  test(
    'the old /bin guesses are refused now that the real paths are known',
    () {
      for (final String path in <String>[
        'https://www.irctc.co.in/bin/trainComposition?trainNo=12951',
        'https://www.irctc.co.in/bin/coachComposition',
        'https://www.irctc.co.in/bin/vacantBerth',
      ]) {
        expect(
          IrctcAllowlist.rejectionReason(Uri.parse(path)),
          isNotNull,
          reason: '$path was a guess and must be refused',
        );
      }
    },
  );

  test('navigation stays on IRCTC hosts only', () {
    expect(
      IrctcAllowlist.mayNavigate('https://www.irctc.co.in/online-charts/'),
      isTrue,
    );
    expect(IrctcAllowlist.mayNavigate('https://irctc.co.in/x'), isTrue);
    expect(
      IrctcAllowlist.mayNavigate('https://evil.example.com/irctc'),
      isFalse,
    );
    expect(IrctcAllowlist.mayNavigate('javascript:alert(1)'), isFalse);
    expect(IrctcAllowlist.mayNavigate('not a url'), isFalse);
  });

  test('booking, payment, login, captcha and otp paths are refused', () {
    for (final String path in <String>[
      'https://www.irctc.co.in/nget/booking/train-list',
      'https://www.irctc.co.in/nget/payment',
      'https://www.irctc.co.in/nget/login',
      'https://www.irctc.co.in/captcha/1234',
      'https://www.irctc.co.in/otp/verify',
      'https://www.irctc.co.in/bin/cancel-ticket',
      'https://www.irctc.co.in/bin/refund',
    ]) {
      expect(
        IrctcAllowlist.rejectionReason(Uri.parse(path)),
        isNotNull,
        reason: '$path must be refused',
      );
    }
  });

  test('another host is refused, even with an allowed path', () {
    expect(
      IrctcAllowlist.rejectionReason(
        Uri.parse('https://example.com/bin/vacantBerth'),
      ),
      isNotNull,
    );
  });

  test('path traversal is refused', () {
    expect(
      IrctcAllowlist.rejectionReason(
        Uri.parse('https://www.irctc.co.in/online-charts/../../bin/booking'),
      ),
      isNotNull,
    );
  });

  test('a query key that smells like booking is refused', () {
    expect(
      IrctcAllowlist.rejectionReason(
        Uri.parse('https://www.irctc.co.in/bin/vacantBerth?bookingId=9'),
      ),
      isNotNull,
    );
  });
}
