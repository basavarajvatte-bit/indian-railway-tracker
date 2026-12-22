import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/config/app_config.dart';
import '../core/errors/app_failure.dart';
import '../core/net/doh_resolver.dart';
import '../models/data_meta.dart';

/// One parsed response from our backend: the payload plus its provenance.
class ApiResponse {
  const ApiResponse({required this.data, required this.meta});

  final Map<String, dynamic> data;
  final DataMeta meta;
}

/// The phone's own resolver could not find the backend. Handled separately from
/// other network errors because it has a specific fix (the DoH fallback).
class _DnsLookupFailure implements Exception {
  const _DnsLookupFailure();
}

/// Talks to our own Worker, never to a railway provider.
///
/// The phone holds no provider key. If no backend is configured for this build,
/// every call fails with [DataUnavailableFailure] and the UI says so.
/// The header the Worker requires. Not a secret: it only stops casual abuse,
/// and it lives here so the app and the Worker cannot drift apart silently.
const String kInstallHeaderName = 'X-RailPath-Install';

class ApiClient {
  ApiClient({http.Client? client, String? baseUrl, Duration? timeout})
      : _client = client ?? http.Client(),
        _baseUrl = baseUrl ?? AppConfig.backendBaseUrl,
        _timeout = timeout ?? const Duration(seconds: 12);

  final http.Client _client;
  final String _baseUrl;
  final Duration _timeout;

  bool get isConfigured => _baseUrl.isNotEmpty;

  String get baseUrl => _baseUrl;

  Future<ApiResponse> get(String path) => _send('GET', path, null);

  Future<ApiResponse> post(String path, Map<String, dynamic> body) =>
      _send('POST', path, body);

  Uri _uri(String path) => Uri.parse('$_baseUrl$path');

  Future<ApiResponse> _send(
    String method,
    String path,
    Map<String, dynamic>? body,
  ) async {
    if (!isConfigured) {
      throw const DataUnavailableFailure(
        'This build has no backend configured, so live data is unavailable.',
      );
    }

    try {
      return await _execute(_client, method, path, body);
    } on _DnsLookupFailure {
      return _viaFallbackDns(method, path, body);
    }
  }

  /// Some mobile networks refuse to resolve the backend's hostname. Ask a public
  /// DNS-over-HTTPS service instead, then connect to that address while keeping
  /// the real hostname for the TLS certificate check.
  Future<ApiResponse> _viaFallbackDns(
    String method,
    String path,
    Map<String, dynamic>? body,
  ) async {
    final String host = _uri(path).host;
    final DohResult resolved = await DohResolver.resolve(host);

    if (!resolved.ok || resolved.address == null) {
      throw NetworkFailure(
        'Your network could not look up $host, and the built-in DNS fallback '
        'did not work either. Try a different network or Wi-Fi.',
      );
    }

    final http.Client fallback = DohResolver.clientFor(host, resolved.address!);
    try {
      return await _execute(fallback, method, path, body);
    } on _DnsLookupFailure {
      throw NetworkFailure(
        'Connected to $host through the DNS fallback, but the request still failed.',
      );
    } finally {
      fallback.close();
    }
  }

  Future<ApiResponse> _execute(
    http.Client client,
    String method,
    String path,
    Map<String, dynamic>? body,
  ) async {
    final http.Response response;
    try {
      final Future<http.Response> pending = method == 'POST'
          ? client.post(
              _uri(path),
              headers: <String, String>{
                'accept': 'application/json',
                'content-type': 'application/json',
                kInstallHeaderName: AppConfig.installId,
              },
              body: jsonEncode(body ?? <String, dynamic>{}),
            )
          : client.get(
              _uri(path),
              headers: <String, String>{
                'accept': 'application/json',
                kInstallHeaderName: AppConfig.installId,
              },
            );
      response = await pending.timeout(_timeout);
    } on TimeoutException {
      throw const NetworkFailure(
        'The request timed out. Check your connection.',
      );
    } on Exception catch (error) {
      if (error.toString().contains('Failed host lookup')) {
        throw const _DnsLookupFailure();
      }
      throw NetworkFailure('Could not reach the server: $error');
    }

    Map<String, dynamic> parsed;
    try {
      final Object? decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('response is not a JSON object');
      }
      parsed = decoded;
    } on FormatException {
      throw ServerFailure(
        'The server sent something this app could not read.',
        statusCode: response.statusCode,
      );
    }

    final Map<String, dynamic> meta = parsed['meta'] is Map<String, dynamic>
        ? parsed['meta'] as Map<String, dynamic>
        : <String, dynamic>{};
    final String? error = meta['error'] as String?;
    final String message =
        (meta['message'] as String?) ?? 'The server refused the request.';

    if (response.statusCode == 429) {
      throw RateLimitedFailure(message);
    }
    if (response.statusCode == 503) {
      throw DataUnavailableFailure(message);
    }
    if (response.statusCode >= 400 || error != null) {
      throw ServerFailure(message, statusCode: response.statusCode);
    }

    final Object? data = parsed['data'];
    return ApiResponse(
      data: data is Map<String, dynamic> ? data : <String, dynamic>{},
      meta: DataMeta.fromJson(meta),
    );
  }

  /// Human-readable connection report for the About screen.
  Future<String> diagnose() async {
    if (!isConfigured) {
      return 'This build has no backend configured.';
    }
    return DohResolver.diagnose(Uri.parse(_baseUrl).host);
  }

  void close() => _client.close();
}
