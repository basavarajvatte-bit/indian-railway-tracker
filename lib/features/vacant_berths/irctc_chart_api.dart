/// The IRCTC chart calls that were actually observed on the official page.
///
/// Everything here comes from a real capture, not from a guess:
///   * `POST /online-charts/api/trainComposition`
///     body: trainNo, jDate (YYYY-MM-DD), boardingStation
///     response: cdd (coach list) plus chartStatusResponseDto, chartOneDate,
///     chartTwoDate, remote, nextRemote, avlRemoteForBooking and friends
///   * `POST /online-charts/api/coachComposition`
///     body: trainNo, boardingStation, remoteStation, trainSourceStation,
///     jDate, coach, cls
///     response: bdd (berths) and coachName
///
/// The old `/bin/...` GET paths were a wrong guess and returned 403. They are
/// kept only inside the debug probe, never in the normal flow.
class IrctcChartApi {
  const IrctcChartApi._();

  static const String trainCompositionPath =
      '/online-charts/api/trainComposition';
  static const String coachCompositionPath =
      '/online-charts/api/coachComposition';

  /// Builds the JavaScript that makes one POST from inside the page, so the
  /// page's own session and headers are used and nothing is copied out.
  ///
  /// The response text comes back as-is; parsing and privacy happen in Dart.
  static String postScript({
    required String path,
    required Map<String, Object?> body,
    required String channel,
    String requestId = '',
  }) {
    final String payload = _jsonLiteral(body);
    return '''
      (async function () {
        try {
          const r = await fetch('$path', {
            method: 'POST',
            credentials: 'include',
            headers: {'content-type': 'application/json', 'accept': 'application/json, text/plain, */*'},
            body: JSON.stringify($payload)
          });
          const t = await r.text();
          $channel.postMessage(JSON.stringify({id: '$requestId', path: '$path', status: r.status, body: t}));
        } catch (e) {
          $channel.postMessage(JSON.stringify({id: '$requestId', path: '$path', status: 0, body: ''}));
        }
      })();
    ''';
  }

  static String _jsonLiteral(Map<String, Object?> body) {
    final StringBuffer buffer = StringBuffer('{');
    bool first = true;
    body.forEach((String key, Object? value) {
      if (!first) {
        buffer.write(',');
      }
      first = false;
      buffer.write('"$key":');
      if (value == null) {
        buffer.write('null');
      } else if (value is num || value is bool) {
        buffer.write(value);
      } else {
        buffer.write('"${value.toString().replaceAll('"', r'\"')}"');
      }
    });
    buffer.write('}');
    return buffer.toString();
  }
}
