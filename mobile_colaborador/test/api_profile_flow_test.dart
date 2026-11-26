import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile_colaborador/app.dart';
import 'package:mobile_colaborador/features/auth/api_auth_repository.dart';

Map<String, Object?> apiUser({
  String displayName = 'Marta Costa',
  String role = 'COLLABORATOR',
}) => {
  'id': 'a9b7b4ba-27c8-4ec1-9e4f-03e424ed3e75',
  'displayName': displayName,
  'role': role,
  'clinicId': null,
  'permissions': {'canCreateOrders': false, 'canCreateWorks': true},
};

http.Response jsonResponse(Map<String, Object?> body, int statusCode) =>
    http.Response(jsonEncode(body), statusCode);

void main() {
  testWidgets('uses API identity in profile and labels local work as demo', (
    tester,
  ) async {
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/auth/mobile/login')) {
        return jsonResponse({
          'data': {
            'token': 'm_${'b' * 43}',
            'user': apiUser(),
            'expiresAt': '2026-11-26T15:00:00.000Z',
          },
        }, 200);
      }
      if (request.url.path.endsWith('/auth/mobile/session')) {
        return jsonResponse({
          'data': {'user': apiUser(displayName: 'Marta Costa Silva')},
        }, 200);
      }
      return http.Response('', 204);
    });
    final repository = ApiAuthRepository(
      baseUrl: 'https://localhost/api/v1',
      client: client,
    );

    await tester.pumpWidget(CollaboratorApp(authRepository: repository));
    await tester.enterText(find.byType(TextField).at(0), 'marta@example.test');
    await tester.enterText(find.byType(TextField).at(1), 'password');
    await tester.tap(find.byType(FilledButton).first);
    await tester.pumpAndSettle();

    expect(find.text('Bom dia, Marta.'), findsOneWidget);
    expect(find.text('DADOS DE DEMONSTRAÇÃO'), findsOneWidget);
    await tester.tap(find.text('Perfil').last);
    await tester.pumpAndSettle();
    expect(find.text('Marta Costa Silva'), findsOneWidget);
    expect(find.text('Identificador da conta'), findsOneWidget);
    expect(find.text('Criar trabalhos'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    repository.dispose();
    client.close();
  });

  testWidgets(
    'rejects authenticated accounts outside the collaborator module',
    (tester) async {
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/auth/mobile/login')) {
          return jsonResponse({
            'data': {
              'token': 'm_${'c' * 43}',
              'user': apiUser(role: 'ADMIN'),
              'expiresAt': '2026-11-26T15:00:00.000Z',
            },
          }, 200);
        }
        return http.Response('', 204);
      });
      final repository = ApiAuthRepository(
      baseUrl: 'https://localhost/api/v1',
        client: client,
      );

      await tester.pumpWidget(CollaboratorApp(authRepository: repository));
      await tester.enterText(
        find.byType(TextField).at(0),
        'admin@example.test',
      );
      await tester.enterText(find.byType(TextField).at(1), 'password');
      await tester.tap(find.byType(FilledButton).first);
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Esta aplicação móvel está disponível para contas de Colaborador.',
        ),
        findsOneWidget,
      );
      expect(find.text('Bom dia, Marta.'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      repository.dispose();
      client.close();
    },
  );
}
