import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/features/vacant_berths/chart_payload.dart';
import 'package:railpath/features/vacant_berths/models.dart';

void main() {
  test(
    'occupancy false is vacant, true is occupied, anything else unknown',
    () {
      // SYNTHETIC shape, only for testing the parser.
      const String json = '''
    [{"coach":"S4","berthNo":23,"berthType":"LB","occupancy":false,
      "from":"JAT","to":"NDLS"},
     {"coach":"S4","berthNo":24,"berthType":"MB","occupancy":true},
     {"coach":"S4","berthNo":25,"berthType":"UB","occupancy":"maybe"}]
    ''';

      final ChartPayload payload = ChartPayload.parse(json);

      expect(payload.records, hasLength(3));
      expect(payload.records[0].occupancy, Occupancy.vacant);
      expect(payload.records[0].number, 23);
      expect(payload.records[0].fromCode, 'JAT');
      expect(payload.records[1].occupancy, Occupancy.occupied);
      expect(payload.records[2].occupancy, Occupancy.unknown);
    },
  );

  test('personal fields are dropped and named, never kept', () {
    const String json = '''
    [{"coach":"B2","berthNo":7,"occupancy":false,
      "passengerName":"Someone","passengerAge":44,"gender":"M",
      "pnr":"1234567890","mobile":"9999999999"}]
    ''';

    final ChartPayload payload = ChartPayload.parse(json);

    expect(payload.records, hasLength(1));
    expect(payload.droppedPersonalFields, isNotEmpty);
    expect(payload.droppedPersonalFields.join(','), contains('passengerName'));
    // Nothing personal may survive into the record.
    expect(payload.records.first.coach, 'B2');
    expect(payload.records.first.number, 7);
  });

  test('nested berth arrays are found', () {
    const String json = '''
    {"cdd":[{"coach":"S1","bdd":[{"bsd":[
      {"berthNo":1,"occupancy":false},
      {"berthNo":2,"occupancy":true}
    ]}]}]}
    ''';

    final ChartPayload payload = ChartPayload.parse(json);
    expect(payload.records.length, greaterThanOrEqualTo(2));
  });

  test('a page that is not JSON is refused with a clear error', () {
    expect(
      () => ChartPayload.parse('<html>login</html>'),
      throwsA(isA<ChartPayloadError>()),
    );
  });

  test('an empty answer is refused', () {
    expect(() => ChartPayload.parse('   '), throwsA(isA<ChartPayloadError>()));
  });
}
