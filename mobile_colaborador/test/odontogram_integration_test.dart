import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile_colaborador/core/api_client.dart';
import 'package:mobile_colaborador/core/odontogram_panel.dart';
import 'package:mobile_colaborador/core/odontogram_repository.dart';
import 'package:mobile_colaborador/core/theme.dart';
import 'package:mobile_colaborador/features/auth/api_auth_repository.dart';
import 'package:mobile_colaborador/features/clinic/clinic_app.dart';
import 'package:mobile_colaborador/features/clinic/clinic_repository.dart';

http.Response _jsonResponse(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  test('OdontogramRepository handles capabilities, read and save conflict', () async {
    var conflictSave = false;
    final client = MockClient((req) async {
      expect(req.headers['authorization'], 'Bearer tok');
      if (req.url.path.endsWith('/odontogram/capabilities')) {
        return _jsonResponse({
          'data': {
            'patientRecords': true,
            'patientDetails': true,
            'odontogram': true,
          },
        });
      }
      if (req.url.path.endsWith('/patient-records/p1/odontogram')) {
        return _jsonResponse({
          'data': {
            'patientId': 'p1',
            'teeth': [
              {
                'fdiCode': 11,
                'status': 'PLANNED',
                'notes': 'Coroa zircónia',
                'dentition': 'PERMANENT',
                'arch': 'MAXILLARY',
              },
            ],
            'workTeeth': [
              {
                'workId': 'w1',
                'typeName': 'Coroa',
                'orderId': 'o1',
                'fdiCode': 11,
                'notes': 'Cor A2',
              },
            ],
          },
        });
      }
      if (req.url.path.endsWith('/works/w1/odontogram')) {
        if (req.method == 'PUT') {
          if (conflictSave) {
            return _jsonResponse({'error': {'code': 'CONFLICT'}}, 409);
          }
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          expect(body['teeth'], [
            {'fdiCode': 11, 'notes': 'Cor A2'},
            {'fdiCode': 55},
          ]);
          return _jsonResponse({
            'data': {
              'workId': 'w1',
              'teeth': [
                {
                  'fdiCode': 11,
                  'notes': 'Cor A2',
                  'dentition': 'PERMANENT',
                  'arch': 'MAXILLARY',
                },
                {
                  'fdiCode': 55,
                  'notes': null,
                  'dentition': 'PRIMARY',
                  'arch': 'MAXILLARY',
                },
              ],
            },
          });
        }
        return _jsonResponse({
          'data': {
            'workId': 'w1',
            'teeth': [
              {
                'fdiCode': 11,
                'notes': 'Cor A2',
                'dentition': 'PERMANENT',
                'arch': 'MAXILLARY',
              },
            ],
          },
        });
      }
      return http.Response('{}', 404);
    });

    final repo = OdontogramRepository(
      Pi4ApiClient(baseUrl: 'https://example.test/api/v1', client: client),
    );
    final caps = await repo.capabilities('tok');
    expect(caps.patientRecords, isTrue);
    expect(caps.patientDetails, isTrue);
    expect(caps.odontogram, isTrue);
    expect(caps.odontogramWritesEnabled, isFalse);

    final patientOdonto = await repo.patientOdontogram('tok', 'p1');
    expect(patientOdonto.teeth.single.fdiCode, 11);
    expect(patientOdonto.teeth.single.status, ToothStatus.planned);
    expect(patientOdonto.workTeeth.single.typeName, 'Coroa');

    final workOdonto = await repo.workOdontogram('tok', 'w1');
    expect(workOdonto.teeth.single.fdiCode, 11);

    final saved = await repo.saveWorkOdontogram('tok', 'w1', const [
      WorkTooth(fdiCode: 11, notes: 'Cor A2'),
      WorkTooth(fdiCode: 55),
    ]);
    expect(saved.teeth.map((t) => t.fdiCode), [11, 55]);

    conflictSave = true;
    await expectLater(
      repo.saveWorkOdontogram('tok', 'w1', const []),
      throwsA(
        isA<ApiTransportError>().having((e) => e.code, 'code', 'CONFLICT'),
      ),
    );
  });

  test('ClinicEntry.parse parses 014 patient record details', () {
    final full = ClinicEntry.parse({
      'id': 'p-1',
      'name': 'Maria Silva',
      'gender': 'Feminino',
      'age': 34,
      'birthDate': '1992-05-14',
      'phone': '+351 912345678',
      'email': 'maria@example.test',
      'nif': '123456789',
      'notes': 'Bruxismo noturno',
    }, ClinicSection.records);

    expect(full.gender, 'Feminino');
    expect(full.age, 34);
    expect(full.nif, '123456789');
    expect(full.description, contains('Feminino'));
    expect(full.description, contains('34 anos'));
    expect(full.description, contains('NIF 123456789'));

    final minimal = ClinicEntry.parse({
      'id': 'p-2',
      'name': 'João Sem Detalhes',
    }, ClinicSection.records);
    expect(minimal.description, 'Ficha · p-2');
    expect(minimal.gender, isNull);
  });

  testWidgets(
    'ClinicApp displays patient details, filters, patient odontogram and edits work teeth across dentitions',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const user = {
        'id': 'u-clinic',
        'displayName': 'Dra. Ana',
        'role': 'CLINIC',
        'email': 'clinica@example.test',
        'clinicId': 'c-1',
        'permissions': {'canCreateOrders': true, 'canCreateWorks': true},
      };

      List<Map<String, Object?>> workTeeth = [
        {
          'fdiCode': 11,
          'notes': 'Cor A2',
          'dentition': 'PERMANENT',
          'arch': 'MAXILLARY',
        },
      ];
      List<Object?>? lastPutPayload;

      final client = MockClient((req) async {
        final path = req.url.path;
        if (path.endsWith('/auth/mobile/login')) {
          return _jsonResponse({
            'data': {
              'token': 'clinic-tok',
              'user': user,
              'expiresAt': DateTime.now()
                  .add(const Duration(hours: 1))
                  .toIso8601String(),
            },
          });
        }
        if (path.endsWith('/auth/mobile/session')) {
          return _jsonResponse({'data': {'user': user}});
        }
        if (path.endsWith('/clinics/c-1')) {
          return _jsonResponse({
            'data': {
              'id': 'c-1',
              'name': 'Clínica Sorriso',
              'nif': '509111222',
              'address': 'Rua Nova 10',
              'email': 'geral@sorriso.test',
              'phone': '210000000',
            },
          });
        }
        if (path.endsWith('/clinics/reports')) {
          return _jsonResponse({
            'data': {
              'summary': [
                {
                  'clinicId': 'c-1',
                  'totalOrders': 1,
                  'totalWorks': 1,
                  'distinctDoctors': 1,
                  'distinctPatients': 2,
                },
              ],
            },
          });
        }
        if (path.endsWith('/operations/capabilities')) {
          return _jsonResponse({
            'data': {'patientRecords': true, 'workflow': false},
          });
        }
        if (path.endsWith('/odontogram/capabilities')) {
          return _jsonResponse({
            'data': {
              'patientRecords': true,
              'patientDetails': true,
              'odontogram': true,
              'odontogramWritesEnabled': true,
            },
          });
        }
        if (path.endsWith('/patients')) {
          return _jsonResponse({
            'data': [
              {
                'id': 'o-1',
                'name': 'Maria Martins',
                'orderId': 'o-1',
              },
            ],
            'page': {'hasMore': false, 'nextCursor': null},
          });
        }
        if (path.endsWith('/patient-records')) {
          return _jsonResponse({
            'data': [
              {
                'id': 'p-fem',
                'name': 'Maria Martins',
                'active': true,
                'createdAt': '2026-11-10T10:00:00Z',
                'gender': 'Feminino',
                'age': 29,
                'birthDate': '1997-03-20',
                'phone': '912000111',
                'email': 'maria@example.test',
                'nif': '222333444',
                'notes': 'Sensibilidade no 11',
              },
              {
                'id': 'p-masc',
                'name': 'Pedro Costa',
                'active': true,
                'createdAt': '2026-11-11T10:00:00Z',
                'gender': 'Masculino',
                'age': 41,
                'nif': '111222333',
              },
            ],
            'page': {'hasMore': false, 'nextCursor': null},
          });
        }
        if (path.endsWith('/patient-records/p-fem')) {
          return _jsonResponse({
            'data': {
              'id': 'p-fem',
              'name': 'Maria Martins',
              'active': true,
              'createdAt': '2026-11-10T10:00:00Z',
              'gender': 'Feminino',
              'age': 29,
              'birthDate': '1997-03-20',
              'phone': '912000111',
              'email': 'maria@example.test',
              'nif': '222333444',
              'notes': 'Sensibilidade no 11',
            },
          });
        }
        if (path.endsWith('/patient-records/p-fem/odontogram')) {
          return _jsonResponse({
            'data': {
              'patientId': 'p-fem',
              'teeth': [
                {
                  'fdiCode': 11,
                  'status': 'PLANNED',
                  'notes': 'Preparar coroa',
                  'dentition': 'PERMANENT',
                  'arch': 'MAXILLARY',
                },
              ],
              'workTeeth': [
                {
                  'workId': 'w-1',
                  'typeName': 'Coroa Zircónia',
                  'orderId': 'o-1',
                  'fdiCode': 11,
                  'notes': 'Cor A2',
                },
              ],
            },
          });
        }
        if (path.endsWith('/orders')) {
          return _jsonResponse({
            'data': [
              {
                'id': 'o-1',
                'patient': {'id': 'p-fem', 'name': 'Maria Martins'},
                'doctor': {'name': 'Dr. Silva'},
                'status': 'Novo',
                'workCount': 1,
                'createdAt': '2026-11-15T12:00:00Z',
              },
            ],
            'page': {'hasMore': false, 'nextCursor': null},
          });
        }
        if (path.endsWith('/orders/o-1')) {
          return _jsonResponse({
            'data': {
              'id': 'o-1',
              'patient': {'id': 'p-fem', 'name': 'Maria Martins'},
              'doctor': {'name': 'Dr. Silva'},
              'status': 'Novo',
              'workCount': 1,
              'createdAt': '2026-11-15T12:00:00Z',
              'works': [
                {'id': 'w-1', 'position': 1, 'typeName': 'Coroa Zircónia'},
              ],
            },
          });
        }
        if (path.endsWith('/works/w-1/odontogram')) {
          if (req.method == 'PUT') {
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            lastPutPayload = body['teeth'] as List<Object?>;
            workTeeth = [
              for (final item in lastPutPayload!.cast<Map<String, dynamic>>())
                {
                  'fdiCode': item['fdiCode'] as int,
                  'notes': item['notes'],
                  'dentition': (item['fdiCode'] as int) >= 51
                      ? 'PRIMARY'
                      : 'PERMANENT',
                  'arch': 'MAXILLARY',
                },
            ];
          }
          return _jsonResponse({
            'data': {'workId': 'w-1', 'teeth': workTeeth},
          });
        }
        return _jsonResponse({}, 404);
      });

      final auth = ApiAuthRepository(
        baseUrl: 'https://example.test/api/v1',
        client: client,
      );
      addTearDown(() {
        auth.dispose();
        client.close();
      });

      await tester.pumpWidget(ClinicApp(repository: auth));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextField).first,
        'clinica@example.test',
      );
      await tester.enterText(find.byType(TextField).last, 'secret123');
      await tester.ensureVisible(find.text('Entrar →'));
      await tester.tap(find.text('Entrar →'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(NavigationDestination, 'Pacientes'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Fichas'));
      await tester.pumpAndSettle();

      expect(find.text('Maria Martins'), findsOneWidget);
      expect(find.text('Pedro Costa'), findsOneWidget);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Feminino'));
      await tester.pumpAndSettle();
      expect(find.text('Maria Martins'), findsOneWidget);
      expect(find.text('Pedro Costa'), findsNothing);

      await tester.tap(find.text('Maria Martins'));
      await tester.pumpAndSettle();

      expect(find.text('FICHA DE PACIENTE'), findsOneWidget);
      expect(find.text('222333444'), findsOneWidget);
      expect(find.text('912000111'), findsOneWidget);
      expect(find.text('Sensibilidade no 11'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Preparar coroa'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Preparar coroa'), findsOneWidget);

      Future<void> scrollToAndTap(Finder finder) async {
        await tester.scrollUntilVisible(
          finder,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      await scrollToAndTap(find.textContaining('Dente 11 · Coroa Zircónia'));

      expect(find.text('Coroa Zircónia'), findsOneWidget);

      await scrollToAndTap(find.widgetWithText(OutlinedButton, '21'));
      await scrollToAndTap(find.widgetWithText(ChoiceChip, 'Decídua (0)'));
      await scrollToAndTap(find.widgetWithText(OutlinedButton, '55'));

      expect(find.text('Odontograma do trabalho · 3'), findsOneWidget);

      await scrollToAndTap(find.text('Guardar odontograma'));

      expect(find.text('Odontograma guardado.'), findsOneWidget);
      expect(
        lastPutPayload?.map((e) => (e as Map<String, dynamic>)['fdiCode']),
        [11, 21, 55],
      );
    },
  );

  testWidgets('LazyWorkOdontogramPanel fetches only on user request', (
    tester,
  ) async {
    var calls = 0;
    final client = MockClient((req) async {
      calls++;
      expect(req.url.path, '/api/v1/works/w-collab/odontogram');
      return _jsonResponse({
        'data': {
          'workId': 'w-collab',
          'teeth': [
            {
              'fdiCode': 46,
              'notes': 'Implante titânio',
              'dentition': 'PERMANENT',
              'arch': 'MANDIBULAR',
            },
          ],
        },
      });
    });

    final repo = OdontogramRepository(
      Pi4ApiClient(baseUrl: 'https://example.test/api/v1', client: client),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: atelierTheme(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: LazyWorkOdontogramPanel(
              repository: repo,
              token: 'collab-tok',
              workId: 'w-collab',
            ),
          ),
        ),
      ),
    );

    expect(calls, 0);
    expect(find.text('Consultar odontograma'), findsOneWidget);

    await tester.tap(find.text('Consultar odontograma'));
    await tester.pumpAndSettle();

    expect(calls, 1);
    expect(find.text('Dente 46'), findsOneWidget);
    expect(find.text('Implante titânio'), findsOneWidget);
  });
}
