import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_colaborador/app.dart';
import 'package:mobile_colaborador/features/auth/auth_session.dart';

void main() {
  Future<void> login(WidgetTester tester) async {
    await tester.pumpWidget(
      CollaboratorApp(authRepository: DemoAuthRepository()),
    );
    await tester.scrollUntilVisible(
      find.text('Entrar →').hitTestable(),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Entrar →'));
    await tester.pumpAndSettle();
  }

  testWidgets('navigation, search, production, history, alerts and logout', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await login(tester);
    expect(find.text('Bom dia, Ana.'), findsOneWidget);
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
}
