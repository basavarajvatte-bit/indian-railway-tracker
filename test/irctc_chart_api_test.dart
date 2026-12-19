import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/features/vacant_berths/irctc_chart_api.dart';

void main() {
  test('the train composition call uses the observed body fields', () {
    final String script = IrctcChartApi.postScript(
      path: IrctcChartApi.trainCompositionPath,
      body: <String, Object?>{
        'trainNo': '12951',
        'jDate': '2026-12-19',
        'boardingStation': 'JAT',
      },
      channel: 'RailPathChart',
    );

    expect(script, contains('/online-charts/api/trainComposition'));
    expect(script, contains('"trainNo":"12951"'));
    expect(script, contains('"jDate":"2026-12-19"'));
    expect(script, contains('"boardingStation":"JAT"'));
    expect(script, contains("method: 'POST'"));
    expect(script, contains('RailPathChart.postMessage'));
  });

  test('the coach composition call carries the fields the page sends', () {
    final String script = IrctcChartApi.postScript(
      path: IrctcChartApi.coachCompositionPath,
      body: <String, Object?>{
        'trainNo': '12951',
        'boardingStation': 'JAT',
        'remoteStation': 'JAT',
        'trainSourceStation': 'JAT',
        'jDate': '2026-12-19',
        'coach': 'S4',
        'cls': 'SL',
      },
      channel: 'RailPathChart',
    );

    for (final String field in <String>[
      '"trainNo"',
      '"boardingStation"',
      '"remoteStation"',
      '"trainSourceStation"',
      '"jDate"',
      '"coach"',
      '"cls"',
    ]) {
      expect(script, contains(field), reason: '$field must be in the body');
    }
  });

  test('no /bin guess path is used by the real calls', () {
    expect(IrctcChartApi.trainCompositionPath, isNot(contains('/bin/')));
    expect(IrctcChartApi.coachCompositionPath, isNot(contains('/bin/')));
  });
}
