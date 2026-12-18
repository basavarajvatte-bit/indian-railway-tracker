import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/config/app_config.dart';
import '../core/errors/app_failure.dart';
import '../models/data_meta.dart';

/// One parsed response from our backend: the payload plus its provenance.
class ApiResponse {
  const ApiResponse({required this.data, required this.meta});

  final Map<String, dynamic> data;
  final DataMeta meta;
}

/// Talks to our own Worker, never to a railway provider.
///
/// The phone holds no provider key. If no backend is configured for this build,
/// every call fails with [DataUnavailableFailure] and the UI says so.
class ApiClient {
  ApiClient({http.Client? client, String? baseUrl, Duration? timeout})
      : _client = client ?? http.Client(),
        _baseUrl = baseUrl ?? AppConfig.backendBaseUrl,
        _timeout = timeout ?? const Duration(seconds: 12);

  final http.Client _client;
  final String _baseUrl;
  final Duration _timeout;

  bool get isConfigured => _baseUrl.isNotEmpty;

  Future<ApiResponse> get(String path) =>
      _send(() => _client.get(_uri(path), headers: _headers));

  Future<ApiResponse> post(String path, Map<String, dynamic> body) => _send(
        () => _client.post(
          _uri(path),
          headers: <String, String>{
            ..._headers,
            'content-type': 'application/json'
          },
          body: jsonEncode(body),
        ),
      );

  Uri _uri(String path) => Uri.parse('$_baseUrl$path');

  static const Map<String, String> _headers = <String, String>{
    'accept': 'application/json',
  };

  Future<ApiResponse> _send(Future<http.Response> Function() request) async {
    if (!isConfigured) {
      throw const DataUnavailableFailure(
        'This build has no backend configured, so live data is unavailable.',
      );
    }

    final http.Response response;
    try {
      response = await request().timeout(_timeout);
    } on TimeoutException {
      throw const NetworkFailure(
          'The request timed out. Check your connection.');
    } on Exception catch (error) {
      throw NetworkFailure('Could not reach the server: $error');
    }

    Map<String, dynamic> body;
    try {
      final Object? decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('response is not a JSON object');
      }
      body = decoded;
    } on FormatException {
      throw ServerFailure(
        'The server sent something this app could not read.',
        statusCode: response.statusCode,
      );
    }

    final Map<String, dynamic> meta = body['meta'] is Map<String, dynamic>
        ? body['meta'] as Map<String, dynamic>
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

    final Object? data = body['data'];
    return ApiResponse(
      data: data is Map<String, dynamic> ? data : <String, dynamic>{},
      meta: DataMeta.fromJson(meta),
    );
  }

  void close() => _client.close();
}
