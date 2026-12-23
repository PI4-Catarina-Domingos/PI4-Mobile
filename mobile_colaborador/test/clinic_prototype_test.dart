import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_colaborador/features/clinic/clinic_prototype.dart';

void main() {
  testWidgets('clinic prototype supports doctor and patient flows', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const ClinicPrototypeApp());
    expect(
      find.text('Protótipo · dados de exemplo · sem ligação à API'),
      findsOneWidget,
    );

    await tester.tap(find.text('Dra. Exemplo 01'));
    await tester.pumpAndSettle();
    expect(find.text('Ficha do médico'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Pacientes').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ativos'));
    await tester.pumpAndSettle();
    expect(find.text('Paciente Demonstração 03'), findsNothing);

    await tester.tap(find.text('Registar paciente'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar no protótipo'));
    await tester.pumpAndSettle();
    expect(find.text('Indica o nome do paciente.'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, 'Paciente Novo');
    await tester.tap(find.text('Guardar no protótipo'));
    await tester.pumpAndSettle();
    expect(find.text('Paciente Novo'), findsOneWidget);

    await tester.tap(find.text('Paciente Novo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abrir odontograma'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('11'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Dentes selecionados: [11]'), findsOneWidget);
    await tester.tap(find.text('Decídua'));
    await tester.pumpAndSettle();
    expect(find.text('11'), findsNothing);
    expect(find.text('Dentes selecionados: nenhum'), findsOneWidget);
    await tester.tap(find.text('55'));
    await tester.pumpAndSettle();
    expect(find.text('Dentes selecionados: [55]'), findsOneWidget);
    await tester.tap(find.text('Limpar seleção'));
    await tester.pumpAndSettle();
    expect(find.text('Dentes selecionados: nenhum'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abrir odontograma'));
    await tester.pumpAndSettle();
    expect(find.text('11'), findsOneWidget);
    expect(find.text('Dentes selecionados: nenhum'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
