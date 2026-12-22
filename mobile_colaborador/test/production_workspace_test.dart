import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile_colaborador/app.dart';
import 'package:mobile_colaborador/features/auth/api_auth_repository.dart';
import 'package:mobile_colaborador/features/production/production_widgets.dart';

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
    if (request.url.path.endsWith('/notifications')) {
      return json({
        'data': [],
        'page': {'hasMore': false, 'nextCursor': null, 'limit': 20},
        'unreadCount': 0,
      });
    }
    if (request.url.path.endsWith('/notes') ||
        request.url.path.endsWith('/documents')) {
      return page([]);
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
    expect(find.text('Não existem notificações.'), findsOneWidget);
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

  testWidgets('sends search, type, stage and ordering to both queues', (
    tester,
  ) async {
    final queries = <Map<String, String>>[];
    await signIn(tester, (request) {
      if (request.url.path.endsWith('/capabilities')) return capabilities(true);
      queries.add(request.url.queryParameters);
      return page([]);
    });
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(NavigationDestination, 'Trabalhos'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Pesquisar trabalhos'),
      'captura',
    );
    await tester.tap(find.text('Filtros'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Tipo de trabalho'),
      'Nome',
    );
    await tester.enterText(find.widgetWithText(TextField, 'Etapa'), 'Prepar');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    final filtered = queries.where(
      (query) =>
          query['q'] == 'captura' &&
          query['type'] == 'Nome' &&
          query['stage'] == 'Prepar',
    );
    expect(filtered.length, 2);
    expect(
      filtered.map((query) => query['assignee']),
      unorderedEquals(['me', 'unassigned']),
    );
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
      scrollable: find
          .descendant(
            of: find.byType(ListView).first,
            matching: find.byType(Scrollable),
          )
          .first,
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

  testWidgets(
    'executes API workflow and reloads persisted detail after restart',
    (tester) async {
      const workId = '33333333-3333-4333-8333-333333333333';
      const stageId = '44444444-4444-4444-8444-444444444444';
      const executionId = '55555555-5555-4555-8555-555555555555';
      var status = 'AVAILABLE';
      var revision = 1;
      String? assigneeId;
      String? pauseReason;
      String? startedAt;
      String? completedAt;
      final actions = <String>[];
      final events = <Map<String, Object?>>[];

      http.Response production(http.Request request) {
        final path = request.url.path;
        if (path.endsWith('/capabilities')) return capabilities(true);
        if (path.endsWith('/execution-commands')) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          final action = body['action'] as String;
          actions.add(action);
          revision++;
          if (action == 'CLAIM') assigneeId = user['id'] as String;
          if (action == 'START') {
            status = 'IN_PROGRESS';
            startedAt = DateTime.now().toUtc().toIso8601String();
          }
          if (action == 'PAUSE') {
            status = 'PAUSED';
            pauseReason = body['reason'] as String;
          }
          if (action == 'RESUME') {
            status = 'IN_PROGRESS';
            pauseReason = null;
          }
          if (action == 'COMPLETE') {
            status = 'COMPLETED';
            completedAt = DateTime.now().toUtc().toIso8601String();
          }
          events.insert(0, {
            'id': 'event-${events.length + 1}',
            'executionId': executionId,
            'actorId': user['id'],
            'operation': action,
            'occurredAt': DateTime.now().toUtc().toIso8601String(),
            if (action == 'PAUSE') 'reason': body['reason'],
          });
          return json({
            'data': {
              'workId': workId,
              'executionId': executionId,
              'status': status,
              'revision': revision,
            },
          });
        }
        if (path.endsWith('/works')) {
          final mine = request.url.queryParameters['assignee'] == 'me';
          final isMine = mine
              ? assigneeId != null
              : assigneeId == null && status == 'AVAILABLE';
          return page(
            isMine
                ? [
                    {
                      'id': workId,
                      'typeName': 'Prótese operacional',
                      'status': status,
                      'executionId': executionId,
                      'stageId': stageId,
                      'revision': revision,
                      'assigneeId': assigneeId,
                    },
                  ]
                : [],
          );
        }
        if (path.endsWith('/stages')) {
          return json({
            'data': [
              {'id': stageId, 'position': 1, 'name': 'Preparação'},
            ],
          });
        }
        if (path.endsWith('/executions')) {
          return json({
            'data': [
              {
                'id': executionId,
                'stageId': stageId,
                'status': status,
                'assigneeId': assigneeId,
                'revision': revision,
                'assignedAt': null,
                'startedAt': startedAt,
                'completedAt': completedAt,
                'pauseReason': pauseReason,
                'pausedAt': status == 'PAUSED'
                    ? DateTime.now().toUtc().toIso8601String()
                    : null,
              },
            ],
          });
        }
        if (path.endsWith('/events')) return page(events);
        if (path.endsWith('/$workId')) {
          return json({
            'data': {
              'id': workId,
              'orderId': '11111111-1111-4111-8111-111111111111',
              'typeName': 'Prótese operacional',
              'revision': revision,
            },
          });
        }
        fail('Unexpected production route: ${request.url}');
      }

      await signIn(tester, production);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(NavigationDestination, 'Trabalhos'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView).first, const Offset(0, -400));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Prótese operacional'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Assumir etapa'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Assumir etapa'));
      await tester.pumpAndSettle();
      expect(find.text('Iniciar execução'), findsOneWidget);

      await tester.ensureVisible(find.text('Iniciar execução'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Iniciar execução'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Pausar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pausar'));
      await tester.pumpAndSettle();
      expect(find.text('Justificação da pausa'), findsOneWidget);
      await tester.tap(find.text('Confirmar'));
      await tester.pumpAndSettle();
      expect(find.text('A justificação é obrigatória.'), findsOneWidget);
      expect(actions, ['CLAIM', 'START']);
      await tester.enterText(find.byType(TextField).last, 'Aguardar material');
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Confirmar'),
            )
            .onPressed,
        isNotNull,
      );
      await tester.tap(find.text('Confirmar'));
      await tester.pumpAndSettle();
      expect(actions, ['CLAIM', 'START', 'PAUSE']);
      expect(status, 'PAUSED', reason: actions.toString());
      expect(find.text('Em pausa'), findsNWidgets(2));
      expect(
        find.textContaining('Justificação: Aguardar material'),
        findsOneWidget,
      );

      await tester.ensureVisible(find.text('Retomar execução'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Retomar execução'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Concluir etapa'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Concluir etapa'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Concluir etapa'));
      await tester.pumpAndSettle();
      expect(status, 'COMPLETED', reason: actions.toString());
      expect(find.byType(ProductionWorkDetailView), findsOneWidget);
      final completedView = tester.widget<ProductionWorkDetailView>(
        find.byType(ProductionWorkDetailView),
      );
      expect(completedView.loading, isFalse);
      expect(completedView.error, isNull);
      expect(completedView.detail, isNotNull);
      expect(completedView.detail!.stages.single.status, 'COMPLETED');
      expect(
        completedView.detail!.events.map((event) => event.operation),
        contains('COMPLETE'),
      );
      expect(
        completedView.detail!.events
            .firstWhere((event) => event.operation == 'PAUSE')
            .reason,
        'Aguardar material',
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await signIn(tester, production);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(NavigationDestination, 'Trabalhos'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView).first, const Offset(0, -400));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Prótese operacional'));
      await tester.pumpAndSettle();
      final reopenedView = tester.widget<ProductionWorkDetailView>(
        find.byType(ProductionWorkDetailView),
      );
      expect(reopenedView.detail!.stages.single.status, 'COMPLETED');
      expect(
        reopenedView.detail!.events.map((event) => event.operation),
        contains('COMPLETE'),
      );
      expect(
        reopenedView.detail!.events
            .firstWhere((event) => event.operation == 'PAUSE')
            .reason,
        'Aguardar material',
      );
    },
  );
}
