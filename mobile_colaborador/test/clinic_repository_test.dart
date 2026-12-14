import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile_colaborador/core/api_client.dart';
import 'package:mobile_colaborador/features/clinic/clinic_repository.dart';

void main() {
  test(
    'clinic follows scoped pages and keeps separate orders for identical names',
    () async {
      final client = MockClient((req) async {
        expect(req.headers['Authorization'], 'Bearer synthetic');
        expect(req.url.path, '/api/v1/patients');
        final cursor = req.url.queryParameters['cursor'];
        return http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'data': [
                {'id': cursor, 'name': 'Teste', 'orderId': cursor},
              ],
              'page': {'hasMore': cursor == '0', 'nextCursor': '1'},
            }),
          ),
          200,
        );
      });
      final repo = ClinicRepository(
        Pi4ApiClient(baseUrl: 'https://example.test/api/v1', client: client),
      );
      final patients = await repo.load('synthetic', ClinicSection.patients);
      expect(patients.map((p) => p.id), ['0', '1']);
    },
  );

  test('clinic order projection excludes internal stages', () {
    final row = ClinicEntry.parse({
      'id': 'order',
      'doctor': {'name': 'D'},
      'patient': {'name': 'P'},
      'workCount': 1,
      'status': 'Novo',
      'stages': ['Interna'],
    }, ClinicSection.orders);
    expect(row.description, contains('Novo'));
    expect(row.description, isNot(contains('Interna')));
  });

  for (final code in [401, 403, 503, 200]) {
    test('clinic handles HTTP $code without sample records', () async {
      final client = MockClient((req) async => http.Response('{}', code));
      final repo = ClinicRepository(
        Pi4ApiClient(baseUrl: 'https://example.test/api/v1', client: client),
      );
      await expectLater(
        repo.load('synthetic', ClinicSection.doctors),
        throwsA(isA<ApiTransportError>()),
      );
    });
  }
}
