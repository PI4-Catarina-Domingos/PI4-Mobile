import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mobile_colaborador/features/clinic/clinic_app.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('clinic reads its directory over Django HTTP', (tester) async {
    await tester.pumpWidget(const ClinicApp());
    await tester.enterText(
      find.byType(TextField).first,
      const String.fromEnvironment('PI4_TEST_EMAIL'),
    );
    await tester.enterText(
      find.byType(TextField).last,
      const String.fromEnvironment('PI4_TEST_PASSWORD'),
    );
    await tester.ensureVisible(find.text('Entrar →'));
    await tester.tap(find.text('Entrar →'));
    await tester.pumpAndSettle(const Duration(milliseconds: 150));
    expect(find.text('Dra. Clínica A'), findsOneWidget);
    expect(find.text('Dra. Clínica B'), findsNothing);
    await tester.tap(find.text('Pacientes').last);
    await tester.pumpAndSettle(const Duration(milliseconds: 150));
    expect(find.text('Paciente A'), findsOneWidget);
    expect(find.text('Paciente B'), findsNothing);
    await tester.tap(find.text('Encomendas').last);
    await tester.pumpAndSettle(const Duration(milliseconds: 150));
    expect(find.text('Paciente A'), findsOneWidget);
    expect(find.text('Paciente B'), findsNothing);
    expect(find.textContaining('Novo'), findsOneWidget);
    await tester.tap(find.byTooltip('Terminar sessão'));
    await tester.pumpAndSettle();
    expect(find.text('Paciente A'), findsNothing);
    expect(find.text('Entrar →'), findsOneWidget);
  });
}
