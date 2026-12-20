/// The only IRCTC paths this app is allowed to touch, and the guard that
/// refuses everything else.
///
/// The owner relaxed the "no scraping" rule for this one feature, with hard
/// limits. This class is where those limits are enforced, so a mistake in a
/// screen cannot turn into a booking, a login or a captcha bypass.
class IrctcAllowlist {
  const IrctcAllowlist._();

  /// Read-only chart and schedule paths. Nothing else may be requested.
  /// The paths that were actually observed on the official page. The old
  /// `/bin/...` guesses returned 403 and are gone.
  static const List<String> allowedPaths = <String>[
    '/online-charts/',
    '/online-charts/api/traincomposition',
    '/online-charts/api/coachcomposition',
    '/online-charts/api/vacantberth',
  ];

  /// Words that must never appear in a request. If one does, the request is
  /// refused before it is sent.
  static const List<String> forbiddenMarkers = <String>[
    'booking',
    'bookticket',
    'payment',
    'pay',
    'captcha',
    'otp',
    'login',
    'signin',
    'sign-in',
    'authenticate',
    'auth/',
    'wallet',
    'refund',
    'cancel',
    'cancel-ticket',
    'passenger',
    'upi',
    'bank',
  ];

  /// Hosts the feature may talk to. IRCTC only, from the phone only.
  static const List<String> allowedHosts = <String>['www.irctc.co.in'];

  /// True when this exact path may be requested.
  static bool isAllowedPath(String path) {
    final String lower = path.toLowerCase();
    if (lower.contains('..')) {
      return false;
    }
    if (forbiddenMarkers.any((String marker) => lower.contains(marker))) {
      return false;
    }
    return allowedPaths.any(
      (String allowed) => lower.contains(allowed.toLowerCase()),
    );
  }

  static bool isAllowedHost(String host) =>
      allowedHosts.contains(host.toLowerCase());

  /// Navigation is allowed only on IRCTC's own hosts. Everything else is
  /// blocked, so the WebView cannot be steered anywhere else.
  static bool mayNavigate(String url) {
    final Uri? uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme) {
      return false;
    }
    if (uri.scheme != 'https' && uri.scheme != 'http') {
      return false;
    }
    final String host = uri.host.toLowerCase();
    return host == 'irctc.co.in' || host.endsWith('.irctc.co.in');
  }

  /// The single entry point used by the fetch layer.
  ///
  /// Returns null when the request is allowed, or a plain reason when it is not,
  /// so the UI can show an honest message instead of failing silently.
  static String? rejectionReason(Uri uri) {
    if (!isAllowedHost(uri.host)) {
      return 'Only IRCTC chart pages may be opened by this feature.';
    }
    if (!isAllowedPath(uri.path)) {
      return 'That IRCTC page is outside the read-only chart feature.';
    }
    if (uri.queryParameters.keys.any(
      (String key) =>
          forbiddenMarkers.any((String m) => key.toLowerCase().contains(m)),
    )) {
      return 'That request looks like a booking or login step, which this app never does.';
    }
    return null;
  }
}
