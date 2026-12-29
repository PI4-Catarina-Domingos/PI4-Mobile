import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:mobile_colaborador/app.dart';
import 'package:mobile_colaborador/core/api_client.dart';
import 'package:mobile_colaborador/core/mobile_sync.dart';
import 'package:mobile_colaborador/features/auth/api_auth_repository.dart';
import 'package:mobile_colaborador/features/auth/auth_session.dart';
import 'package:mobile_colaborador/features/production/production_widgets.dart';
import 'package:mobile_colaborador/features/workspace/collaboration_repository.dart';

const apiBaseUrl = String.fromEnvironment('PI4_API_BASE_URL');
const testEmail = String.fromEnvironment('PI4_TEST_EMAIL');
const testPassword = String.fromEnvironment('PI4_TEST_PASSWORD');
const forwardEmail = String.fromEnvironment('PI4_TEST_FORWARD_EMAIL');
const forwardUserId = String.fromEnvironment('PI4_TEST_FORWARD_USER_ID');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'mobile Android app executes persistent workflow over the real API',
    (tester) async {
      if (apiBaseUrl.isEmpty ||
          testEmail.isEmpty ||
          testPassword.isEmpty ||
          forwardEmail.isEmpty ||
          forwardUserId.isEmpty) {
        fail(
          'Defina PI4_API_BASE_URL, PI4_TEST_EMAIL, PI4_TEST_PASSWORD e os '
          'dados PI4_TEST_FORWARD_* '
          'para o ensaio Android isolado.',
        );
      }

      await tester.pumpWidget(const CollaboratorApp());
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, testEmail);
      await tester.enterText(find.byType(TextField).last, testPassword);
      await tester.ensureVisible(find.text('Entrar →'));
      await tester.tap(find.text('Entrar →'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(find.textContaining('Olá,'), findsOneWidget);
      await captureEvidence(tester, 'collab_home');

      await tester.tap(find.widgetWithText(NavigationDestination, 'Trabalhos'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Pesquisar trabalhos'),
        'Nome',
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
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Nome na captura'),
        120,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Nome na captura'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Filtros'),
        -120,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      if (find.text('Limpar filtros').evaluate().isEmpty) {
        await tester.tap(find.text('Filtros'));
        await tester.pumpAndSettle();
      }
      await center(tester, 'Limpar filtros');
      await tester.tap(find.text('Limpar filtros'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Nome na captura'),
        140,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nome na captura'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(find.text('Assumir etapa'), findsOneWidget);
      await captureEvidence(tester, 'collab_ready');
      final apiAuth = ApiAuthRepository(baseUrl: apiBaseUrl);
      final session = await apiAuth.login(testEmail, testPassword);
      final recipientAuth = ApiAuthRepository(baseUrl: apiBaseUrl);
      final recipientSession = await recipientAuth.login(
        forwardEmail,
        testPassword,
      );
      final collaboration = ApiCollaborationRepository(apiAuth.apiClient);
      final workId = await _findActiveWorkId(apiBaseUrl, session.token!);
      await center(tester, 'Assumir etapa');
      await tester.tap(find.text('Assumir etapa'));
      await tester.pumpAndSettle();
      await center(tester, 'Iniciar execução');
      await tester.tap(find.text('Iniciar execução'));
      await tester.pumpAndSettle();
      // Lose the response after Django commits the note. Only read its receipt
      // on reconnect, never repost it or replay a production command.
      final sync = tester.widget<SyncScope>(find.byType(SyncScope)).notifier!;
      final token = sync.session.token!;
      late String receipt;
      await expectLater(
        sync.track(token, workId, 'NOTE', null, (key) async {
          receipt = key;
          final response = await http.post(
            Uri.parse('$apiBaseUrl/works/$workId/notes'),
            headers: {
              'Authorization': 'Bearer $token',
              'Idempotency-Key': key,
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'content': 'Verificação persistente do ensaio Android.',
            }),
          );
          expect(response.statusCode, 201);
          throw TimeoutException('Lost response');
        }),
        throwsA(isA<TimeoutException>()),
      );
      expect(sync.link, LinkState.offline);
      expect(
        (await sync.store.read('operations'))[receipt]!['status'],
        'Pendente',
      );
      await expectLater(
        sync.track(
          token,
          workId,
          'COMPLETE',
          1,
          (_) async => fail('Offline replay'),
        ),
        throwsA(
          isA<ApiTransportError>().having((e) => e.code, 'code', 'OFFLINE'),
        ),
      );
      await sync.refresh();
      await tester.pumpAndSettle();
      expect(sync.online, isTrue);
      expect(
        (await sync.store.read('operations'))[receipt]!['status'],
        'Sincronizada',
      );
      await collaboration.uploadDocument(
        session.token!,
        workId,
        'android-acceptance.pdf',
        Uint8List.fromList(
          '%PDF-1.4\nPI4 isolated acceptance\n%%EOF'.codeUnits,
        ),
      );
      final notes = await collaboration.notes(session.token!, workId);
      expect(notes, hasLength(1));
      final documents = await collaboration.documents(session.token!, workId);
      final notifications = await collaboration.notifications(session.token!);
      expect(
        notes.map((note) => note.content),
        contains('Verificação persistente do ensaio Android.'),
      );
      expect(
        documents.map((document) => document.name),
        contains('android-acceptance.pdf'),
      );
      final download = await apiAuth.apiClient.send(
        'GET',
        'works/$workId/documents/${documents.single.id}',
        token: session.token,
      );
      expect(download.statusCode, 200);
      expect(
        utf8.decode(download.bodyBytes),
        '%PDF-1.4\nPI4 isolated acceptance\n%%EOF',
      );
      expect(
        notifications.items.map((item) => item.type),
        containsAll(['NOTE_ADDED', 'DOCUMENT_ADDED']),
      );
      await expectLater(
        collaboration.documents(recipientSession.token!, workId),
        throwsA(CollaborationFailure.notFound),
      );
      final offlineAuth = ApiAuthRepository(
        // Exercise a refused connection on the device without involving the host bridge.
        baseUrl: 'http://127.0.0.1:1/api/v1',
        requestTimeout: const Duration(seconds: 1),
      );
      await expectLater(
        offlineAuth.login(testEmail, testPassword),
        throwsA(isA<AuthException>()),
      );
      expect((await apiAuth.refreshSession(session)).id, session.user.id);
      offlineAuth.dispose();

      await center(tester, 'Pausar');
      await tester.tap(find.text('Pausar'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField).last,
        'Aguardar validação sintética.',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Confirmar'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Justificação: Aguardar validação sintética.'),
        findsOneWidget,
      );
      await center(tester, 'Retomar execução');
      await captureEvidence(tester, 'collab_pause');
      await tester.tap(find.text('Retomar execução'));
      await tester.pumpAndSettle();
      await center(tester, 'Concluir etapa');
      await tester.tap(find.text('Concluir etapa'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ProductionWorkDetailView>(
              find.byType(ProductionWorkDetailView),
            )
            .detail
            ?.stages
            .first
            .status,
        'COMPLETED',
        reason: 'Confirmar a conclusão antes de reiniciar',
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(const CollaboratorApp());
      await tester.pumpAndSettle(const Duration(milliseconds: 150));
      expect(find.textContaining('Olá,'), findsOneWidget);
      expect(find.text('Entrar →'), findsNothing);
      await tester.tap(find.widgetWithText(NavigationDestination, 'Trabalhos'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Nome na captura'),
        140,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nome na captura'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      final restored = tester.widget<ProductionWorkDetailView>(
        find.byType(ProductionWorkDetailView),
      );
      expect(
        restored.detail?.stages.first.status,
        'COMPLETED',
        reason: restored.error ?? 'Confirmação da etapa persistida',
      );
      // Stages are lazy ListView children on smaller Android screens.
      await tester.scrollUntilVisible(
        find.text('Etapas'),
        180,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Concluída'), findsOneWidget);
      expect(find.text('Preparação'), findsOneWidget);
      expect(find.text('Retomar execução'), findsNothing);
      await tester.scrollUntilVisible(
        find.text('Notas e documentos privados'),
        400,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Verificação persistente do ensaio Android.'),
        findsOneWidget,
      );
      expect(find.text('android-acceptance.pdf'), findsOneWidget);
      await tester.tap(
        find.widgetWithText(NavigationDestination, 'Notificações'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Nova nota no trabalho'), findsOneWidget);
      expect(find.text('Novo documento no trabalho'), findsOneWidget);
      await captureEvidence(tester, 'collab_alerts');
      await tester.tap(find.text('Marcar todas como lidas'));
      await tester.pumpAndSettle();
      expect(find.text('0 por ler'), findsOneWidget);
      expect(
        (await collaboration.notifications(session.token!)).unreadCount,
        0,
      );

      await tester.tap(find.widgetWithText(NavigationDestination, 'Trabalhos'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Nome na captura'),
        140,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nome na captura'));
      await tester.pumpAndSettle();
      await center(tester, 'Assumir etapa');
      await tester.tap(find.text('Assumir etapa'));
      await tester.pumpAndSettle();
      await center(tester, 'Encaminhar');
      await tester.tap(find.text('Encaminhar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Colaborador elegível'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.textContaining(forwardUserId.split('-').first).last,
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField).last,
        'Transferência validada no ensaio Android.',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Encaminhar'));
      await tester.pumpAndSettle();
      expect(
        find.text('Este trabalho já não está disponível para a sua conta.'),
        findsOneWidget,
      );
      final recipientEvents = await recipientAuth.apiClient.send(
        'GET',
        'works/$workId/events',
        token: recipientSession.token,
      );
      expect(recipientEvents.statusCode, 200);
      final recipientEventBody = jsonDecode(recipientEvents.body);
      expect(
        (recipientEventBody['data'] as List).first['operation'],
        'FORWARD',
      );
      final recipientNotifications = ApiCollaborationRepository(
        recipientAuth.apiClient,
      );
      expect(
        (await recipientNotifications.notifications(recipientSession.token!))
            .items
            .map((item) => item.type),
        contains('WORK_ASSIGNED'),
      );

      await tester.tap(find.widgetWithText(NavigationDestination, 'Perfil'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Terminar sessão'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await center(tester, 'Terminar sessão');
      await tester.tap(find.text('Terminar sessão'));
      await tester.pumpAndSettle();
      expect(find.text('Entrar →'), findsOneWidget);
      // The independent repository login has its own token. Logout revokes one session.
      expect((await apiAuth.refreshSession(session)).id, session.user.id);
      await apiAuth.logout(session);
      await expectLater(
        collaboration.notifications(session.token!),
        throwsA(CollaborationFailure.sessionExpired),
      );
      await recipientAuth.logout(recipientSession);
      recipientAuth.dispose();
      apiAuth.dispose();
    },
  );
}

Future<String> _findActiveWorkId(String baseUrl, String token) async {
  final repository = ApiAuthRepository(baseUrl: baseUrl);
  try {
    final response = await repository.apiClient.send(
      'GET',
      'works',
      query: {
        'assignee': 'unassigned',
        'status': 'AVAILABLE',
        'limit': '100',
        'q': 'Nome na captura',
      },
      token: token,
    );
    if (response.statusCode != 200) {
      throw StateError('Não foi possível consultar os trabalhos do ensaio.');
    }
    final parsed =
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    final data = parsed['data'];
    if (data is! List || data.isEmpty || data.first is! Map<String, dynamic>) {
      throw StateError('O trabalho sintético não aparece na fila atribuída.');
    }
    final id = (data.first as Map<String, dynamic>)['id'];
    if (id is! String) throw StateError('A fila não devolveu um ID válido.');
    return id;
  } finally {
    repository.dispose();
  }
}

Future<void> center(WidgetTester tester, String label) async {
  final finder = find.text(label);
  await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
  await tester.pumpAndSettle();
  expect(finder.hitTestable(), findsOneWidget);
}

// Optional evidence for the isolated Android acceptance fixtures only.
Future<void> captureEvidence(WidgetTester tester, String name) async {
  if (!const bool.fromEnvironment('PI4_CAPTURE_EVIDENCE')) return;
  await tester.pumpAndSettle();
  debugPrint('PT3_CAPTURE $name');
  await Future<void>.delayed(const Duration(seconds: 3));
}
