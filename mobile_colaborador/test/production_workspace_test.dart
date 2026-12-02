import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile_colaborador/app.dart';
import 'package:mobile_colaborador/features/auth/api_auth_repository.dart';

const user = {
  'id': 'a9b7b4ba-27c8-4ec1-9e4f-03e424ed3e75',
  'displayName': 'Rita Valente',
  'role': 'COLLABORATOR',
  'email': 'fixture@example.test',
  'clinicId': null,
  'permissions': {'canCreateOrders': false, 'canCreateWorks': true},
};
const token = 'm_test_only';

http.Response json(Map<String, Object?> body, [int status = 200]) =>
    http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

Future<void> signIn(
  WidgetTester tester,
  FutureOr<http.Response> Function(http.Request) production, {
  Duration expiry = const Duration(minutes: 30),
  void Function()? logout,
}) async {
  final client = MockClient((request) async {
    expect(request.followRedirects, isFalse);
    if (request.url.path.endsWith('/auth/mobile/login')) {
      return json({
        'data': {
          'token': token,
          'user': user,
          'expiresAt': DateTime.now().add(expiry).toIso8601String(),
        },
      });
    }
    expect(request.headers['authorization'], 'Bearer $token');
    if (request.url.path.endsWith('/auth/mobile/session')) {
      return json({
        'data': {'user': user},
      });
    }
    if (request.url.path.endsWith('/auth/mobile/logout')) {
      logout?.call();
      return http.Response('', 204);
    }
    expect(request.url.path, startsWith('/api/v1/works'));
    return production(request);
  });
  final auth = ApiAuthRepository(
    baseUrl: 'http://127.0.0.1/api/v1',
    client: client,
  );
  addTearDown(() {
    auth.dispose();
    client.close();
  });
  await tester.pumpWidget(CollaboratorApp(authRepository: auth));
  await tester.enterText(find.byType(TextField).first, 'fixture@example.test');
  await tester.enterText(find.byType(TextField).last, 'synthetic');
  await tester.ensureVisible(find.text('Entrar →'));
  await tester.tap(find.text('Entrar →'));
  await tester.pump();
}

http.Response capabilities(bool available) => json({
  'data': {
    'available': available,
    'reasonCode': available ? null : 'PRODUCTION_NOT_CONFIGURED',
  },
});

http.Response page(List<Object> rows) => json({
  'data': rows,
  'page': {'hasMore': false, 'nextCursor': null, 'limit': 20},
});

void main() {
  testWidgets('separates loading, unconfigured production and notifications', (
    tester,
  ) async {
    final pending = Completer<http.Response>();
    final paths = <String>[];
    await signIn(tester, (request) {
      paths.add(request.url.path);
      return pending.future;
    });
    expect(find.text('A consultar produção'), findsOneWidget);
    pending.complete(capabilities(false));
    await tester.pumpAndSettle();
    expect(find.text('Olá, Rita.'), findsOneWidget);
    expect(find.text('Produção indisponível'), findsOneWidget);
    expect(find.text('Sem trabalhos nas suas filas'), findsNothing);
    await tester.tap(find.widgetWithText(NavigationDestination, 'Trabalhos'));
    await tester.pumpAndSettle();
    expect(paths, everyElement('/api/v1/works/capabilities'));
    await tester.tap(
      find.widgetWithText(NavigationDestination, 'Notificações'),
    );
    await tester.pumpAndSettle();
    expect(find.text('Notificações indisponíveis'), findsOneWidget);
    expect(find.text('Sem trabalhos nas suas filas'), findsNothing);
  });

  testWidgets('requires two successful queue pages before displaying empty', (
    tester,
  ) async {
    final selectors = <String?>[];
    final pendingQueues = Completer<http.Response>();
    await signIn(tester, (request) {
      if (request.url.path.endsWith('/capabilities')) return capabilities(true);
      selectors.add(request.url.queryParameters['assignee']);
      return pendingQueues.future;
    });
    await tester.pump();
    expect(find.text('Produção disponível'), findsOneWidget);
    expect(find.text('Sem trabalhos nas suas filas'), findsNothing);
    pendingQueues.complete(page([]));
    await tester.pumpAndSettle();
    expect(selectors, unorderedEquals(['me', 'unassigned']));
    expect(find.text('Sem trabalhos nas suas filas'), findsOneWidget);
  });

  testWidgets('shows only authorized summaries from the queue API', (
    tester,
  ) async {
    await signIn(tester, (request) {
      if (request.url.path.endsWith('/capabilities')) return capabilities(true);
      if (request.url.queryParameters['assignee'] == 'me') {
        return page([
          {
            'id': '33333333-3333-4333-8333-333333333333',
            'typeName': 'Prótese da API',
            'status': 'IN_PROGRESS',
            'patientName': 'Campo fora da projeção móvel',
          },
        ]);
      }
      return page([]);
    });
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(NavigationDestination, 'Trabalhos'));
    await tester.pumpAndSettle();
    expect(find.text('Prótese da API'), findsOneWidget);
    expect(find.text('Campo fora da projeção móvel'), findsNothing);
    expect(find.text('Executar etapa'), findsNothing);
  });

  testWidgets('retries network failure without fabricating an empty queue', (
    tester,
  ) async {
    var failed = true;
    await signIn(tester, (_) async {
      if (failed) throw http.ClientException('synthetic offline');
      return capabilities(false);
    });
    await tester.pumpAndSettle();
    expect(find.text('Falha de comunicação'), findsOneWidget);
    expect(find.text('Sem trabalhos nas suas filas'), findsNothing);
    failed = false;
    await tester.tap(find.text('Tentar novamente'));
    await tester.pumpAndSettle();
    expect(find.text('Produção indisponível'), findsOneWidget);
  });

  testWidgets('distinguishes a forbidden feature from a revoked session', (
    tester,
  ) async {
    var status = 403;
    await signIn(
      tester,
      (_) => json({
        'error': {'code': 'REJECTED'},
      }, status),
    );
    await tester.pumpAndSettle();
    expect(find.text('Acesso à produção negado'), findsOneWidget);
    expect(find.text('Olá, Rita.'), findsOneWidget);
    status = 401;
    await tester.tap(find.text('Tentar novamente'));
    await tester.pumpAndSettle();
    expect(find.text('Entrar →'), findsOneWidget);
    expect(find.textContaining('expirou ou foi revogada'), findsOneWidget);
    expect(find.text('Olá, Rita.'), findsNothing);
  });

  testWidgets('invalidates an expired session even while offline', (
    tester,
  ) async {
    await signIn(
      tester,
      (_) => capabilities(false),
      expiry: const Duration(seconds: 20),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 21));
    await tester.pumpAndSettle();
    expect(find.textContaining('expirou ou foi revogada'), findsOneWidget);
  });

  testWidgets('logout revokes the API session and returns to a clean login', (
    tester,
  ) async {
    var loggedOut = false;
    await signIn(
      tester,
      (_) => capabilities(false),
      logout: () => loggedOut = true,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(NavigationDestination, 'Perfil'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Terminar sessão'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Terminar sessão'));
    await tester.pumpAndSettle();
    expect(loggedOut, isTrue);
    expect(find.text('Entrar →'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField).last).controller!.text,
      isEmpty,
    );
  });
}
