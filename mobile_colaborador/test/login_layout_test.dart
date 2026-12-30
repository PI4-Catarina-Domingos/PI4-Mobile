import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_colaborador/app.dart';
import 'package:mobile_colaborador/features/clinic/clinic_app.dart';

void main() {
  for (final clinic in [true, false]) {
    for (final size in [const Size(320, 640), const Size(412, 915)]) {
      testWidgets(
        'login shows missing API and clears password ($clinic, $size)',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = size;
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetPhysicalSize);
          await tester.pumpWidget(
            clinic
                ? const ClinicApp(baseUrl: '')
                : const CollaboratorApp(apiBaseUrl: ''),
          );
          final fields = find.byType(TextField);
          await tester.enterText(fields.first, 'demo@example.test');
          await tester.enterText(fields.last, 'synthetic-only');
          final submit = find.text('Entrar →');
          await tester.ensureVisible(submit);
          await tester.pumpAndSettle();
          await tester.tap(submit);
          await tester.pumpAndSettle();
          expect(find.textContaining('não está configurado'), findsOneWidget);
          expect(
            tester.widget<TextField>(fields.last).controller!.text,
            isEmpty,
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
