/// Build-time configuration.
///
/// Nothing secret may ever live here: this file is compiled into the APK and can
/// be read by anyone who downloads it. Provider keys belong in the backend.
class AppConfig {
  const AppConfig._();

  /// Short commit this build came from, or 'local' outside CI.
  /// Sent as X-RailPath-Install on every Worker call. Fixed and public: it is a
  /// speed bump for casual abuse, not a secret.
  static const String installId = 'railpath-android';

  static const String gitSha = String.fromEnvironment(
    'GIT_SHA',
    defaultValue: 'local',
  );

  static const String appVersion = '0.30.0+56';

  /// Base URL of our own backend. Empty means "no backend configured", and the
  /// app must then behave exactly as if every remote capability were absent.
  static const String backendBaseUrl = String.fromEnvironment(
    'BACKEND_BASE_URL',
  );

  /// True while the app is showing sample data instead of a real source.
  static const bool usingSampleData = bool.fromEnvironment('USE_SAMPLE_DATA');

  /// Where the offline timetable pack is downloaded from. Empty means the app
  /// has no pack source and will say so instead of pretending to search.
  static const String railPackUrl = String.fromEnvironment('RAILPACK_URL');

  /// Age after which cached reference data is shown as stale.
  static const Duration referenceDataMaxAge = Duration(days: 180);

  /// Age after which a live report is downgraded from LIVE to LAST_REPORTED.
  static const Duration liveReportMaxAge = Duration(minutes: 10);

  static bool get hasBackend => backendBaseUrl.isNotEmpty;
}
