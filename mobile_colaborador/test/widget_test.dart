import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_colaborador/features/auth/application/auth_controller.dart';
import 'package:mobile_colaborador/app.dart';

import 'support/fake_auth.dart';

void main() {
  Future<void> login(
    WidgetTester tester, {
    String role = 'COLLABORATOR',
  }) async {
    await tester.pumpWidget(
      Pi4MobileApp(
        controller: AuthController(
          gateway: FakeAuthGateway(role: role),
          store: MemorySessionStore(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('login-email')),
      'student@example.test',
    );
    await tester.enterText(
      find.byKey(const Key('login-password')),
      'test-password',
    );
    await tester.ensureVisible(find.byKey(const Key('login-submit')));
    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pumpAndSettle();
  }

  testWidgets('login validates fields before calling the service', (
    tester,
  ) async {
    final gateway = FakeAuthGateway();
    final controller = AuthController(
      gateway: gateway,
      store: MemorySessionStore(),
    );
    await tester.pumpWidget(Pi4MobileApp(controller: controller));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pumpAndSettle();
    expect(find.text('Introduza um endereço de email válido.'), findsOneWidget);
    expect(gateway.lastToken, isNull);
  });

  testWidgets('clinic identity reaches the clinic home', (tester) async {
    await login(tester, role: 'CLINIC');
    expect(find.text('Portal da clínica'), findsOneWidget);
    expect(find.text('CLINIC'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('administrator identity reaches the admin home', (tester) async {
    await login(tester, role: 'ADMIN');
    expect(find.text('Administração'), findsOneWidget);
    expect(find.text('ADMIN'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('navigation, search, production, history, alerts and logout', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await login(tester);
    expect(find.text('Bom dia, Conta.'), findsOneWidget);
    await tester.tap(find.text('Trabalhos').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'inexistente');
    await tester.pumpAndSettle();
    expect(find.text('Sem trabalhos'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'TR-0151');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aparelho Ortodôntico'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abrir execução'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Iniciar execução').hitTestable(),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Iniciar execução'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Pausar').hitTestable(),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Pausar'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Confirmar pausa'),
          )
          .onPressed,
      isNull,
    );
    await tester.enterText(find.byType(TextField), 'Aguardar material');
    await tester.ensureVisible(find.text('Confirmar pausa'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirmar pausa'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Retomar etapa').hitTestable(),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Retomar etapa'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Concluir etapa').hitTestable(),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Concluir etapa'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Concluir etapa').last);
    await tester.pumpAndSettle();
    expect(find.text('Preparação'), findsOneWidget);
    expect(find.text('20%'), findsOneWidget);
    await tester.tap(find.byTooltip('Voltar'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Histórico da sessão'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.descendant(
        of: find.byType(ListTile),
        matching: find.text('Etapa pausada: Aguardar material'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Alertas'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Marcar todas como lidas'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nova etapa disponível'));
    await tester.pumpAndSettle();
    expect(find.text('Aparelho Ortodôntico'), findsOneWidget);
    await tester.tap(find.text('Perfil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Terminar sessão'));
    await tester.pumpAndSettle();
    expect(find.text('Entrar'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'small display, large text and keyboard sheet stay within layout',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await login(tester);
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.text('Abrir trabalho').hitTestable(),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Abrir trabalho'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Abrir execução'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Pausar').hitTestable(),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Pausar'));
      await tester.pumpAndSettle();
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Teste de teclado');
      await tester.ensureVisible(find.text('Confirmar pausa'));
      await tester.pumpAndSettle();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      tester.view.resetViewInsets();
    },
  );

  testWidgets('closing the login keyboard restores the logo and form', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      Pi4MobileApp(
        controller: AuthController(
          gateway: FakeAuthGateway(),
          store: MemorySessionStore(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('login-password')));
    await tester.pump();
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    await tester.pumpAndSettle();
    final scroll = tester
        .widget<SingleChildScrollView>(find.byType(SingleChildScrollView))
        .controller!;
    expect(scroll.offset, greaterThan(0));
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    expect(scroll.offset, 0);
    expect(tester.takeException(), isNull);
  });
}
