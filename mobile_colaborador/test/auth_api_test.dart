import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile_colaborador/features/auth/data/auth_api.dart';

const userJson = {
  'id': '00000000-0000-4000-8000-000000000001',
  'displayName': 'Conta de demonstração',
  'role': 'COLLABORATOR',
  'clinicId': null,
  'permissions': {'canCreateOrders': false, 'canCreateWorks': true},
};

void main() {
  const token = 'm_aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
  final baseUri = Uri.parse('http://10.0.2.2:3001');

  test(
    'mobile login uses the dedicated endpoint and returns a Bearer token',
    () async {
      late http.Request captured;
      final api = AuthApi(
        baseUri: baseUri,
        client: MockClient((request) async {
          captured = request;
          return http.Response(
            jsonEncode({
              'data': {
                'token': token,
                'user': userJson,
                'expiresAt': '2026-11-18T12:30:00.000Z',
              },
            }),
            200,
          );
        }),
      );

      final session = await api.login('student@example.test', 'password');

      expect(captured.url.path, '/api/v1/auth/mobile/login');
      expect(captured.headers.containsKey('authorization'), isFalse);
      expect(jsonDecode(captured.body), {
        'email': 'student@example.test',
        'password': 'password',
      });
      expect(session.token, token);
      expect(session.user.role, 'COLLABORATOR');
    },
  );

  test('session and logout send only the mobile Bearer token', () async {
    final requests = <http.Request>[];
    final api = AuthApi(
      baseUri: baseUri,
      client: MockClient((request) async {
        requests.add(request);
        if (request.url.path.endsWith('/session')) {
          return http.Response(
            jsonEncode({
              'data': {'user': userJson},
            }),
            200,
          );
        }
        return http.Response('', 204);
      }),
    );

    expect((await api.currentSession(token)).role, 'COLLABORATOR');
    await api.logout(token);

    expect(requests.map((request) => request.url.path), [
      '/api/v1/auth/mobile/session',
      '/api/v1/auth/mobile/logout',
    ]);
    expect(
      requests.every(
        (request) => request.headers['authorization'] == 'Bearer $token',
      ),
      isTrue,
    );
    expect(
      requests.every(
        (request) => request.headers.containsKey('cookie') == false,
      ),
      isTrue,
    );
  });

  test('401 login and session responses are distinguished', () async {
    final api = AuthApi(
      baseUri: baseUri,
      client: MockClient((_) async => http.Response('{}', 401)),
    );

    await expectLater(
      api.login('student@example.test', 'wrong'),
      throwsA(
        isA<AuthFailure>().having(
          (failure) => failure.kind,
          'kind',
          AuthFailureKind.invalidCredentials,
        ),
      ),
    );
    await expectLater(
      api.currentSession(token),
      throwsA(
        isA<AuthFailure>().having(
          (failure) => failure.kind,
          'kind',
          AuthFailureKind.expiredSession,
        ),
      ),
    );
  });

  test('server connection failures are exposed as unavailable', () async {
    final api = AuthApi(
      baseUri: baseUri,
      client: MockClient((_) async => throw http.ClientException('offline')),
    );

    await expectLater(
      api.login('student@example.test', 'password'),
      throwsA(
        isA<AuthFailure>().having(
          (failure) => failure.kind,
          'kind',
          AuthFailureKind.unavailable,
        ),
      ),
    );
  });
}
