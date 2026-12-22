/// What the chart response says about whether the chart is ready.
///
/// Verified from a real capture of the official page: the field is
/// `chartStatusResponseDto` and it carries `chartOneFlag`, `chartTwoFlag` and
/// `chartStatus`. Nothing else here is guessed: if the field is missing or says
/// something we do not recognise, the answer is `unknown`, never "prepared".
enum ChartPrepared { prepared, notPrepared, unknown }

class ChartStatus {
  const ChartStatus({
    required this.prepared,
    this.chartOneFlag,
    this.chartTwoFlag,
    this.chartStatus,
    this.remoteStationCode,
  });

  final ChartPrepared prepared;
  final bool? chartOneFlag;
  final bool? chartTwoFlag;
  final String? chartStatus;

  /// The station the chart is being read from, as the page reports it. This is
  /// what coachComposition must be given; it is never guessed from the journey.
  final String? remoteStationCode;

  /// Reads the verified fields out of a trainComposition response.
  static ChartStatus parse(Object? payload) {
    final Map<String, dynamic>? root = _asMap(payload);
    if (root == null) {
      return const ChartStatus(prepared: ChartPrepared.unknown);
    }
    final Map<String, dynamic>? dto = _asMap(root['chartStatusResponseDto']);
    if (dto == null) {
      return const ChartStatus(prepared: ChartPrepared.unknown);
    }

    final bool? one = _asBool(dto['chartOneFlag']);
    final bool? two = _asBool(dto['chartTwoFlag']);
    final String? text = dto['chartStatus']?.toString();

    final String? remote = dto['remoteStationCode']?.toString();

    if (one == true || two == true) {
      return ChartStatus(
        prepared: ChartPrepared.prepared,
        chartOneFlag: one,
        chartTwoFlag: two,
        chartStatus: text,
        remoteStationCode: remote,
      );
    }
    if (one == false && two == false) {
      return ChartStatus(
        prepared: ChartPrepared.notPrepared,
        chartOneFlag: one,
        chartTwoFlag: two,
        chartStatus: text,
        remoteStationCode: remote,
      );
    }
    // One known flag plus one missing flag is not enough to claim anything.
    return ChartStatus(
      prepared: ChartPrepared.unknown,
      chartOneFlag: one,
      chartTwoFlag: two,
      chartStatus: text,
      remoteStationCode: remote,
    );
  }

  /// The date the train left its origin, straight from the response.
  ///
  /// A chart is keyed on this date, not on the passenger's boarding date.
  static DateTime? originDate(Object? payload) {
    final Map<String, dynamic>? root = _asMap(payload);
    final Object? raw = root?['trainStartDate'];
    if (raw == null) {
      return null;
    }
    final String text = raw.toString();
    final RegExpMatch? match = RegExp(r'(\d{4})-(\d{2})-(\d{2})')
        .firstMatch(text);
    if (match == null) {
      return null;
    }
    final int? year = int.tryParse(match.group(1)!);
    final int? month = int.tryParse(match.group(2)!);
    final int? day = int.tryParse(match.group(3)!);
    if (year == null || month == null || day == null) {
      return null;
    }
    if (month < 1 || month > 12 || day < 1 || day > 31) {
      return null;
    }
    return DateTime(year, month, day);
  }

  static Map<String, dynamic>? _asMap(Object? node) {
    if (node is Map<String, dynamic>) {
      // Some endpoints wrap the payload in a data field.
      final Object? data = node['data'];
      if (data is Map<String, dynamic> &&
          (node['chartStatusResponseDto'] == null)) {
        return data;
      }
      return node;
    }
    return null;
  }

  static bool? _asBool(Object? value) {
    if (value is bool) {
      return value;
    }
    if (value is String) {
      final String lower = value.toLowerCase().trim();
      if (lower == 'true' || lower == 'y' || lower == 'yes' || lower == '1') {
        return true;
      }
      if (lower == 'false' || lower == 'n' || lower == 'no' || lower == '0') {
        return false;
      }
    }
    if (value is num) {
      return value != 0;
    }
    return null;
  }
}
