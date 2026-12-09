import 'dart:typed_data';

import 'package:http/http.dart' as http;

class Esp32ApiService {
  Esp32ApiService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  static const _timeout = Duration(seconds: 4);

  void close() => _client.close();

  bool isValidIpv4(String value) {
    final parts = value.trim().split('.');
    if (parts.length != 4) return false;
    for (final part in parts) {
      final number = int.tryParse(part);
      if (number == null || number < 0 || number > 255 || part.isEmpty) return false;
    }
    return true;
  }

  Uri _uri(String ip, {int? port, String path = '/'}) =>
      Uri(scheme: 'http', host: ip.trim(), port: port, path: path);

  Future<int> checkHealth(String ip) async {
    final stopwatch = Stopwatch()..start();
    final response = await _client.get(_uri(ip, path: '/status')).timeout(_timeout);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Camera returned HTTP ${response.statusCode}');
    }
    stopwatch.stop();
    return stopwatch.elapsedMilliseconds;
  }

  Uri streamUri(String ip) => _uri(ip, port: 81, path: '/stream');

  Future<void> setControl(String ip, String variable, int value) async {
    final response = await _client
        .get(_uri(ip, path: '/control').replace(queryParameters: {'var': variable, 'val': '$value'}))
        .timeout(_timeout);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Control request failed (${response.statusCode})');
    }
  }

  Future<Uint8List> capture(String ip) async {
    final response = await _client.get(_uri(ip, path: '/capture')).timeout(const Duration(seconds: 8));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Snapshot request failed (${response.statusCode})');
    }
    return response.bodyBytes;
  }
}
