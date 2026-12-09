import 'package:campulse/services/esp32_api_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('Esp32ApiService', () {
    test('validates dotted IPv4 addresses and rejects invalid octets', () {
      final service = Esp32ApiService();
      addTearDown(service.close);
      expect(service.isValidIpv4('192.168.1.45'), isTrue);
      expect(service.isValidIpv4('10.0.0.256'), isFalse);
      expect(service.isValidIpv4('camera.local'), isFalse);
      expect(service.isValidIpv4('192.168.1'), isFalse);
    });

    test('builds the expected relay control request', () async {
      Uri? requestUri;
      final service = Esp32ApiService(client: MockClient((request) async {
        requestUri = request.url;
        return http.Response('OK', 200);
      }));

      await service.setControl('192.168.1.45', 'relay', 1);

      expect(requestUri?.scheme, 'http');
      expect(requestUri?.host, '192.168.1.45');
      expect(requestUri?.path, '/control');
      expect(requestUri?.queryParameters, {'var': 'relay', 'val': '1'});
    });

    test('stream URL uses port 81 and the stream endpoint', () {
      final service = Esp32ApiService();
      expect(service.streamUri('192.168.1.45').toString(), 'http://192.168.1.45:81/stream');
    });
  });
}
