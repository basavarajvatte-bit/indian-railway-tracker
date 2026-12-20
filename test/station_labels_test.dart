import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/core/stations/station_labels.dart';

void main() {
  setUp(() {
    StationLabels.loadFromJson(
      '{"stations":[{"c":"ST","n":"Surat"},{"c":"BCT","n":"Mumbai Central"}]}',
    );
  });

  test('a known code becomes "Name (CODE)"', () {
    expect(StationLabels.label('ST'), 'Surat (ST)');
    expect(StationLabels.label('bct'), 'Mumbai Central (BCT)');
  });

  test('an unknown code stays a code, never a guess', () {
    expect(StationLabels.label('ZZZZ'), 'ZZZZ');
    expect(StationLabels.label(''), '');
  });
}
