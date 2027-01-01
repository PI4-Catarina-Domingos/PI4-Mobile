import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile_colaborador/core/api_client.dart';
import 'package:mobile_colaborador/features/clinic/clinic_repository.dart';

void main() {
  test('monthly report accepts Django months and keeps clinic scope', () {
    ClinicReportMonthly parse(String month, {String clinic = 'A'}) =>
        ClinicReportMonthly.parse({
          'clinicId': clinic,
          'month': month,
          'totalOrders': 1,
          'totalWorks': 2,
        }, 'A');

    expect(parse('2026-12').month, DateTime(2026, 12));
    expect(parse('2027-01-01T00:00:00Z').month, DateTime.utc(2027));
    for (final invalid in ['2026-00', '2026-13', '2026-1', 'invalid']) {
      expect(() => parse(invalid), throwsFormatException);
    }
    expect(() => parse('2026-12', clinic: 'B'), throwsFormatException);
  });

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

  test(
    'linked orders retain their public work list and reject the wrong order',
    () async {
      final client = MockClient((req) async {
        expect(req.headers['authorization'], 'Bearer scoped');
        final detail = {
          'id': 'order',
          'doctor': {'name': 'D'},
          'patient': {'name': 'P'},
          'status': 'Aceite',
          'workCount': 1,
          'works': [
            {
              'id': 'w',
              'position': 1,
              'typeName': 'Coroa',
              'stages': ['Interna'],
            },
          ],
        };
        if (req.url.path.endsWith('/orders')) {
          expect(req.url.queryParameters['patientId'], 'p1');
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'data': [detail],
                'page': {'hasMore': false},
              }),
            ),
            200,
          );
        }
        return http.Response(jsonEncode({'data': detail}), 200);
      });
      final repo = ClinicRepository(
        Pi4ApiClient(baseUrl: 'https://example.test/api/v1', client: client),
      );
      final entries = await repo.load(
        'scoped',
        ClinicSection.orders,
        patientId: 'p1',
      );
      final works = await repo.order('scoped', entries.single.id);
      expect(works.last.name, 'Coroa');
      expect(works.last.reference, isNull);
      expect(works.last.description, 'Trabalho 1');
      await expectLater(
        repo.order('scoped', 'other'),
        throwsA(isA<ApiTransportError>()),
      );
    },
  );

  test(
    'clinic report applies the scoped date range and parses details',
    () async {
      Map<String, String>? query;
      final client = MockClient((req) async {
        query = req.url.queryParameters;
        return http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'data': {
                'filters': {
                  'clinicId': 'clinic',
                  'from': '2026-01-01',
                  'to': '2026-01-31',
                },
                'summary': [
                  {
                    'clinicId': 'clinic',
                    'clinicName': 'Clínica A',
                    'totalOrders': 2,
                    'totalWorks': 3,
                    'distinctDoctors': 1,
                    'distinctPatients': 2,
                    'associatedUsers': 1,
                    'lastOrderAt': '2026-01-31T10:00:00Z',
                  },
                ],
                'byWorkType': [
                  {'clinicId': 'clinic', 'workType': 'Coroa', 'totalWorks': 3},
                ],
                'monthly': [
                  {
                    'clinicId': 'clinic',
                    'month': '2026-01',
                    'totalOrders': 2,
                    'totalWorks': 3,
                  },
                ],
              },
            }),
          ),
          200,
        );
      });
      final repo = ClinicRepository(
        Pi4ApiClient(baseUrl: 'https://example.test/api/v1', client: client),
      );

      final report = await repo.report(
        'synthetic',
        'clinic',
        from: DateTime(2026, 1, 1),
        to: DateTime(2026, 1, 31),
      );

      expect(query, {
        'clinicId': 'clinic',
        'from': '2026-01-01',
        'to': '2026-01-31',
      });
      expect(report.summary.single.totalWorks, 3);
      expect(report.byWorkType.single.workType, 'Coroa');
      expect(report.monthly.single.totalOrders, 2);
    },
  );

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
