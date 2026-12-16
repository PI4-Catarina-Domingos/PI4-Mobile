import 'dart:convert';

import '../../core/api_client.dart';

enum ClinicSection {
  doctors('mobile/clinic/doctors', 'Médicos'),
  patients('patients', 'Pacientes'),
  orders('orders', 'Encomendas'),
  records('patient-records', 'Fichas');

  const ClinicSection(this.path, this.label);
  final String path;
  final String label;
}

class ClinicEntry {
  const ClinicEntry(this.id, this.name, this.description);

  final String id;
  final String name;
  final String description;

  factory ClinicEntry.parse(Map<String, dynamic> row, ClinicSection section) {
    final id = row['id'] as String;
    if (section == ClinicSection.orders) {
      final name = row['patient']['name'] as String;
      final doctor = row['doctor']['name'] as String;
      final status = row['status'] as String;
      final count = row['workCount'] as int;
      if (id.isEmpty || name.trim().isEmpty || count < 0) {
        throw const FormatException();
      }
      return ClinicEntry(
        id,
        name,
        '$doctor · $status · Trabalhos ($count)\n$id',
      );
    }
    final name = row['name'] as String;
    if (id.isEmpty || name.trim().isEmpty) throw const FormatException();
    if (section == ClinicSection.records) {
      return ClinicEntry(id, name, 'Ficha · $id');
    }
    final description = section == ClinicSection.patients
        ? 'Encomenda ${row['orderId'] as String}'
        : '${row['specialty'] as String} · ${row['licenseNumber'] as String}';
    return ClinicEntry(id, name, description);
  }
}

class ClinicRepository {
  ClinicRepository(this.client);
  final Pi4ApiClient client;

  Future<bool> hasRegistry(String token) async {
    final body = await _get(token, 'operations/capabilities');
    return body['data'] is Map && body['data']['patientRecords'] == true;
  }

  Future<Map<String, dynamic>> _get(
    String token,
    String path, {
    Map<String, String>? query,
  }) async {
    final result = await client.send('GET', path, token: token, query: query);
    if (result.statusCode == 401 || result.statusCode == 403) {
      throw const ApiTransportError(
        'UNAUTHENTICATED',
        'A sessão deixou de ser válida.',
      );
    }
    if (result.statusCode != 200) {
      throw const ApiTransportError(
        'UNAVAILABLE',
        'A consulta está indisponível. Tente novamente.',
      );
    }
    try {
      return jsonDecode(utf8.decode(result.bodyBytes)) as Map<String, dynamic>;
    } on Object {
      throw const ApiTransportError(
        'INVALID_RESPONSE',
        'Dados da clínica em formato inválido.',
      );
    }
  }

  Future<List<ClinicEntry>> order(String token, String id) async {
    final body = await _get(token, 'orders/$id');
    try {
      final order = body['data'] as Map<String, dynamic>;
      final works = order['works'] as List;
      if (order['id'] != id || order['workCount'] != works.length) {
        throw const FormatException();
      }
      return [
        ClinicEntry.parse(order, ClinicSection.orders),
        for (final work in works)
          ClinicEntry(
            work['id'] as String,
            work['typeName'] as String,
            'Trabalho ${work['position']}',
          ),
      ];
    } on Object {
      throw const ApiTransportError(
        'INVALID_RESPONSE',
        'Dados da encomenda em formato inválido.',
      );
    }
  }

  Future<List<ClinicEntry>> load(
    String token,
    ClinicSection section, {
    String? patientId,
  }) async {
    final rows = <ClinicEntry>[];
    var cursor = 0;
    while (true) {
      final body = await _get(
        token,
        section.path,
        query: {
          'limit': '100',
          'cursor': cursor.toString(),
          if (section == ClinicSection.records) 'active': 'true',
          'patientId': ?patientId,
        },
      );
      try {
        final batch =
            (section == ClinicSection.doctors
                    ? body['data']['doctors']
                    : body['data'])
                as List;
        rows.addAll(batch.map((row) => ClinicEntry.parse(row, section)));
        final page = body['page'] as Map<String, dynamic>;
        if (page['hasMore'] == false) return rows;
        final next = int.parse(page['nextCursor'] as String);
        if (next <= cursor || batch.isEmpty) throw const FormatException();
        cursor = next;
      } on Object {
        throw const ApiTransportError(
          'INVALID_RESPONSE',
          'Dados da clínica em formato inválido.',
        );
      }
    }
  }
}
