import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile_colaborador/core/api_client.dart';
import 'package:mobile_colaborador/core/api_environment.dart';

void main() {
  test('local HTTP is restricted to local debug', () {
    const bridge = 'http://10.0.2.2:8000/api/v1';
    expect(ApiEnvironment.endpoint(bridge).path, '/api/v1/');
    expect(
      () => ApiEnvironment.endpoint(bridge, debug: false),
      throwsArgumentError,
    );
    expect(
      () => ApiEnvironment.endpoint('http://api.example.test/api/v1'),
      throwsArgumentError,
    );
    expect(
      () => ApiEnvironment.endpoint(
        'https://api.example.test/api/v1',
        environment: 'typo',
      ),
      throwsArgumentError,
    );
  });

  for (final env in ['staging', 'production']) {
    test('$env needs explicit HTTPS, hostname and versioned API', () {
      Uri parse(String value) =>
          ApiEnvironment.endpoint(value, environment: env, debug: false);
      expect(parse('https://api.example.test/api/v1/').path, '/api/v1/');
      for (final value in [
        'http://api.example.test/api/v1',
        'https://localhost/api/v1',
        'https://127.0.0.1/api/v1',
        'https://api.example.test/api/v2',
        'https://api.example.test/api/v1?password=synthetic',
        'https://api.example.test/api/v1/#foo',
        'https://user:token@api.example.test/api/v1',
      ]) {
        expect(() => parse(value), throwsArgumentError, reason: value);
      }
    });
  }

  test(
    'rejects invalid relative paths before sending a Bearer token',
    () async {
      var sent = 0;
      final mock = MockClient((req) async {
        sent++;
        return http.Response('', 204);
      });
      final client = Pi4ApiClient(
        baseUrl: 'https://api.example.test/api/v1',
        client: mock,
      );
      for (final path in [
        '/',
        '//example.test',
        'works/../private',
        'a/%2e%2e',
        'https://example.test/',
      ]) {
        await expectLater(
          client.send('GET', path, token: 'synthetic'),
          throwsA(isA<ApiTransportError>()),
        );
      }
      expect(sent, 0);
      mock.close();
    },
  );
}
