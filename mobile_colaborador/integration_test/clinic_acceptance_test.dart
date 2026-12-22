import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mobile_colaborador/core/mobile_store.dart';
import 'package:mobile_colaborador/core/mobile_sync.dart';
import 'package:mobile_colaborador/features/clinic/clinic_app.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('SQLite upgrades an isolated v1 database without losing rows', (
    t,
  ) async {
    final file = path.join(
      await getDatabasesPath(),
      'test-${const Uuid().v4()}.db',
    );
    final db = await openDatabase(
      file,
      version: 1,
      onCreate: (db, v) => MobileStore.migrate(db, 0, v),
    );
    await db.execute("INSERT INTO snapshot VALUES ('test',X'00')");
    await db.close();
    final upgraded = await openDatabase(
      file,
      version: MobileStore.version,
      onUpgrade: MobileStore.migrate,
    );
    expect(await upgraded.getVersion(), 2);
    expect(await upgraded.query('snapshot'), hasLength(1));
    expect(await upgraded.query('operations'), isEmpty);
    await upgraded.close();
    await deleteDatabase(file);
  });

  testWidgets(
    'two clinic sessions, real directory, order scope, restoration and revocation',
    (tester) async {
      Future<void> settle() =>
          tester.pumpAndSettle(const Duration(milliseconds: 150));
      Future<void> tab(String label) async {
        await tester.tap(find.widgetWithText(NavigationDestination, label));
        await settle();
      }

      Future<void> login(String email) async {
        await tester.enterText(find.byType(TextField).first, email);
        await tester.enterText(
          find.byType(TextField).last,
          const String.fromEnvironment('PI4_TEST_PASSWORD'),
        );
        FocusManager.instance.primaryFocus?.unfocus();
        await settle();
        await tester.ensureVisible(find.text('Entrar →'));
        await tester.tap(find.text('Entrar →'));
        await settle();
      }

      Future<void> tap(String label) async {
        await tester.ensureVisible(find.text(label).first);
        await tester.tap(find.text(label).first);
        await settle();
      }

      MobileSync engine() =>
          tester.widget<SyncScope>(find.byType(SyncScope)).notifier!;
      await tester.pumpWidget(const ClinicApp());
      await settle();
      await login(const String.fromEnvironment('PI4_TEST_EMAIL'));
      expect(find.text('Alfa'), findsOneWidget);
      final first = engine();
      await first.refresh();
      await settle();
      expect(first.rows, hasLength(1));
      expect(first.rows.single.keys, isNot(contains('patient')));
      final file = first.store.db.path;
      final encrypted = await first.store.db.query('snapshot');
      expect(encrypted, isNotEmpty);
      for (final item in encrypted) {
        final bytes = item['payload'] as List<int>;
        expect(
          String.fromCharCodes(bytes),
          isNot(contains(first.rows.single['id'])),
        );
      }
      await tab('Médicos');
      expect(find.text('Dra. Clínica B'), findsNothing);
      await tap('Dra. Clínica A');
      expect(find.text('TEST-A'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await settle();
      expect(find.byType(TextField), findsOneWidget);
      await tab('Pacientes');
      expect(find.text('Paciente B'), findsNothing);
      if (const bool.fromEnvironment('PI4_TEST_REGISTRY')) {
        await tap('Fichas');
        await tap('Paciente A');
        expect(find.text('FICHA DE PACIENTE'), findsOneWidget);
        await tester.tap(find.text('Paciente A').last);
        await settle();
      } else {
        await tap('Paciente A');
      }
      await tester.scrollUntilVisible(
        find.text('Trabalho A'),
        180,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await settle();
      expect(find.text('Trabalho A'), findsOneWidget);
      expect(find.text('Trabalho B'), findsNothing);
      expect(find.text('Etapa interna'), findsNothing);
      await tab('Encomendas');
      expect(find.text('Paciente A'), findsOneWidget);
      await tab('Perfil');
      expect(find.text('Alfa'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await settle();
      await tester.pumpWidget(const ClinicApp());
      await settle();
      expect(find.text('Alfa'), findsOneWidget);
      expect(engine().store.db.path, file);
      await tester.tap(find.byTooltip('Terminar sessão'));
      await settle();
      expect(await databaseExists(file), false);
      await login(const String.fromEnvironment('PI4_TEST_OTHER'));
      expect(find.text('Beta'), findsOneWidget);
      expect(engine().store.db.path, isNot(file));
      await tab('Encomendas');
      expect(find.text('Paciente B'), findsOneWidget);
      expect(find.text('Paciente A'), findsNothing);
      final auth = engine();
      await auth.auth.logout(auth.session);
      await auth.refresh();
      await settle();
      expect(find.text('Entrar →'), findsOneWidget);
      expect(find.text('Paciente B'), findsNothing);
    },
  );
}
