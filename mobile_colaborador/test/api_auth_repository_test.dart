import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile_colaborador/features/auth/api_auth_repository.dart';
import 'package:mobile_colaborador/features/auth/auth_session.dart';

Map<String, Object?> identity({
  String displayName = 'Marta Costa',
  String role = 'COLLABORATOR',
  bool canCreateOrders = false,
  bool canCreateWorks = true,
}) => {
  'id': 'a9b7b4ba-27c8-4ec1-9e4f-03e424ed3e75',
  'email': 'collaborator@example.test',
  'displayName': displayName,
  'role': role,
  'clinicId': null,
  'permissions': {
    'canCreateOrders': canCreateOrders,
    'canCreateWorks': canCreateWorks,
  },
};

http.Response jsonResponse(Map<String, Object?> body, int statusCode) =>
    http.Response(jsonEncode(body), statusCode);

void main() {
  test('uses mobile login, session and logout contracts', () async {
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      if (request.url.path.endsWith('/auth/mobile/login')) {
        return jsonResponse({
          'data': {
            'token': 'm_${'a' * 43}',
            'user': identity(),
            'expiresAt': '2026-11-26T15:00:00.000Z',
          },
        }, 200);
      }
      if (request.url.path.endsWith('/auth/mobile/session')) {
        return jsonResponse({
          'data': {'user': identity(displayName: 'Marta Costa Silva')},
        }, 200);
      }
      if (request.url.path.endsWith('/auth/mobile/logout')) {
        return http.Response('', 204);
      }
      return http.Response('', 404);
    });
    final repository = ApiAuthRepository(
      baseUrl: 'https://localhost/api/v1',
      client: client,
    );

    final session = await repository.login('marta@example.test', 'secret');
    expect(session.isDemo, isFalse);
    expect(session.user.displayName, 'Marta Costa');
    expect(session.user.canCreateWorks, isTrue);
    expect(requests[0].method, 'POST');
    expect(requests[0].url.path, '/api/v1/auth/mobile/login');
    expect(jsonDecode(requests[0].body), {
      'email': 'marta@example.test',
      'password': 'secret',
    });

    final refreshed = await repository.refreshSession(session);
    expect(refreshed.displayName, 'Marta Costa Silva');
    expect(requests[1].method, 'GET');
    expect(requests[1].url.path, '/api/v1/auth/mobile/session');
    expect(requests[1].headers['authorization'], 'Bearer ${session.token}');

    await repository.logout(session);
    expect(requests[2].method, 'POST');
    expect(requests[2].url.path, '/api/v1/auth/mobile/logout');
    expect(requests[2].headers['authorization'], 'Bearer ${session.token}');
    repository.dispose();
    client.close();
  });

  test('maps invalid credentials without exposing response details', () async {
    final client = MockClient(
      (_) async => jsonResponse({
        'error': {'code': 'INVALID_CREDENTIALS', 'requestId': 'private-id'},
      }, 401),
    );
    final repository = ApiAuthRepository(
      baseUrl: 'https://localhost/api/v1',
      client: client,
    );

    await expectLater(
      repository.login('wrong@example.test', 'wrong'),
      throwsA(
        isA<AuthException>()
            .having((error) => error.code, 'code', 'INVALID_CREDENTIALS')
            .having(
              (error) => error.message,
              'message',
              'Email ou palavra-passe incorretos.',
            ),
      ),
    );
    repository.dispose();
    client.close();
  });

  test('requires HTTPS outside local debug hosts', () {
    expect(
      () => ApiAuthRepository(baseUrl: 'http://api.example.test/api/v1'),
      throwsArgumentError,
    );
    final remoteClient = MockClient((_) async => http.Response('', 204));
    final remoteRepository = ApiAuthRepository(
      baseUrl: 'https://api.example.test/api/v1',
      client: remoteClient,
    );
    remoteRepository.dispose();
    remoteClient.close();
  });
}
