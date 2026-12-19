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
        Uri.parse('https://www.irctc.co.in/bin/trainComposition?trainNo=12951'),
      ),
      isNull,
    );
    expect(
      IrctcAllowlist.rejectionReason(
        Uri.parse('https://www.irctc.co.in/bin/vacantBerth?trainNo=12951'),
      ),
      isNull,
    );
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
