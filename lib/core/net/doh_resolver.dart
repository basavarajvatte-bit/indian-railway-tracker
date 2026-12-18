import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

/// Result of one DNS-over-HTTPS lookup.
class DohResult {
  const DohResult({this.address, this.endpoint, this.error});

  final String? address;
  final String? endpoint;
  final String? error;

  bool get ok => address != null;

  @override
  String toString() =>
      ok ? '$address via $endpoint' : 'failed: ${error ?? 'unknown'}';
}

class _CacheEntry {
  const _CacheEntry(this.address, this.expires);

  final String address;
  final DateTime expires;
}

/// Resolves a hostname without the phone's DNS.
///
/// Some mobile networks refuse to resolve `*.workers.dev`. Chrome hides that by
/// using its own secure DNS, while an app gets the raw system resolver and fails
/// with "No address associated with hostname". This class asks a public
/// DNS-over-HTTPS service instead, over a plain HTTPS request.
///
/// It is a fallback only: the normal path still uses the system resolver, so a
/// healthy network behaves exactly as before.
class DohResolver {
  const DohResolver._();

  /// Tried in order. The IP-based endpoints are last on purpose: they work even
  /// when the phone cannot resolve any name at all.
  static const List<String> endpoints = <String>[
    'https://cloudflare-dns.com/dns-query',
    'https://dns.google/resolve',
    'https://1.1.1.1/dns-query',
    'https://8.8.8.8/resolve',
  ];

  static const Duration _timeout = Duration(seconds: 6);

  static final Map<String, _CacheEntry> _cache = <String, _CacheEntry>{};

  static Future<DohResult> resolve(String host, {http.Client? client}) async {
    final _CacheEntry? cached = _cache[host];
    if (cached != null && cached.expires.isAfter(DateTime.now())) {
      return DohResult(address: cached.address, endpoint: 'cache');
    }

    final http.Client httpClient = client ?? http.Client();
    String? lastError;
    try {
      for (final String base in endpoints) {
        try {
          final Uri uri = Uri.parse('$base?name=$host&type=A');
          final http.Response response = await httpClient
              .get(
                uri,
                headers: <String, String>{'accept': 'application/dns-json'},
              )
              .timeout(_timeout);

          if (response.statusCode != 200) {
            lastError = '$base answered ${response.statusCode}';
            continue;
          }

          final Object? decoded = jsonDecode(response.body);
          if (decoded is! Map<String, dynamic>) {
            lastError = '$base sent something unreadable';
            continue;
          }

          final Object? answers = decoded['Answer'];
          if (answers is! List<dynamic>) {
            lastError = '$base returned no answer section';
            continue;
          }

          for (final Object? answer in answers) {
            if (answer is! Map<String, dynamic>) {
              continue;
            }
            if (answer['type'] != 1) {
              continue; // A records only
            }
            final Object? data = answer['data'];
            if (data is String && data.isNotEmpty) {
              final int ttl = answer['TTL'] is num
                  ? (answer['TTL'] as num).toInt()
                  : 300;
              _cache[host] = _CacheEntry(
                data,
                DateTime.now().add(Duration(seconds: ttl.clamp(30, 3600))),
              );
              return DohResult(address: data, endpoint: base);
            }
          }
          lastError = '$base had no A record';
        } on Exception catch (error) {
          lastError = '$base failed: $error';
        }
      }
      return DohResult(error: lastError ?? 'no DNS endpoint answered');
    } finally {
      if (client == null) {
        httpClient.close();
      }
    }
  }

  /// An HTTP client that connects to [address] but keeps [host] for TLS, so the
  /// certificate is still checked against the real name.
  static http.Client clientFor(String host, String address) {
    final HttpClient io = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    io.connectionFactory = (Uri uri, String? proxyHost, int? proxyPort) async {
      final String target = uri.host == host ? address : uri.host;
      final Socket socket = await Socket.connect(
        target,
        uri.port,
        timeout: const Duration(seconds: 15),
      );
      return ConnectionTask.fromSocket(
        Future<Socket>.value(socket),
        socket.destroy,
      );
    };
    return IOClient(io);
  }

  /// What the app can tell a user (or a developer) about this host.
  static Future<String> diagnose(String host) async {
    final StringBuffer report = StringBuffer()
      ..writeln('Host: $host')
      ..writeln('System DNS: ${await _systemLookup(host)}');
    final DohResult doh = await resolve(host);
    report.writeln('Fallback DNS: $doh');
    return report.toString();
  }

  static Future<String> _systemLookup(String host) async {
    try {
      final List<InternetAddress> addresses = await InternetAddress.lookup(host)
          .timeout(_timeout);
      if (addresses.isEmpty) {
        return 'no addresses';
      }
      return addresses.map((InternetAddress a) => a.address).join(', ');
    } on Exception catch (error) {
      return 'failed: $error';
    }
  }
}
