import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/features/vacant_berths/chart_status.dart';

void main() {
  test('chart prepared when a verified flag is true', () {
    final ChartStatus status = ChartStatus.parse(<String, dynamic>{
      'chartStatusResponseDto': <String, dynamic>{
        'chartOneFlag': true,
        'chartTwoFlag': false,
        'chartStatus': 'PREPARED',
      },
    });

    expect(status.prepared, ChartPrepared.prepared);
    expect(status.chartOneFlag, isTrue);
  });

  test('chart not prepared when both verified flags are false', () {
    final ChartStatus status = ChartStatus.parse(<String, dynamic>{
      'chartStatusResponseDto': <String, dynamic>{
        'chartOneFlag': false,
        'chartTwoFlag': false,
      },
    });

    expect(status.prepared, ChartPrepared.notPrepared);
  });

  test('one missing flag is not enough to claim anything', () {
    final ChartStatus status = ChartStatus.parse(<String, dynamic>{
      'chartStatusResponseDto': <String, dynamic>{'chartOneFlag': false},
    });

    expect(status.prepared, ChartPrepared.unknown);
  });

  test('a response without the field is unknown, never prepared', () {
    expect(
      ChartStatus.parse(<String, dynamic>{'error': 'x'}).prepared,
      ChartPrepared.unknown,
    );
    expect(ChartStatus.parse(null).prepared, ChartPrepared.unknown);
  });

  test(
    'the remote station code comes from the chart, never from the journey',
    () {
      final ChartStatus status = ChartStatus.parse(<String, dynamic>{
        'chartStatusResponseDto': <String, dynamic>{
          'chartOneFlag': true,
          'chartTwoFlag': false,
          'remoteStationCode': 'SUR',
        },
      });

      expect(status.remoteStationCode, 'SUR');
      expect(
        ChartStatus.parse(<String, dynamic>{
          'chartStatusResponseDto': <String, dynamic>{'chartOneFlag': true},
        }).remoteStationCode,
        isNull,
        reason:
            'a missing code must stay null, not become the boarding station',
      );
    },
  );

  test('origin date comes from trainStartDate', () {
    final DateTime? origin = ChartStatus.originDate(<String, dynamic>{
      'trainStartDate': '2026-12-19T00:00:00',
    });

    expect(origin, DateTime(2026, 12, 19));
  });

  test('a missing or silly origin date is null, not today', () {
    expect(ChartStatus.originDate(<String, dynamic>{}), isNull);
    expect(
      ChartStatus.originDate(<String, dynamic>{'trainStartDate': 'soon'}),
      isNull,
    );
  });
}
