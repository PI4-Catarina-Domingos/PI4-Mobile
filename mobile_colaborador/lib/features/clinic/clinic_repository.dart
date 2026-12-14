import 'dart:convert';

import '../../core/api_client.dart';

enum ClinicSection {
  doctors('mobile/clinic/doctors', 'Médicos'),
  patients('patients', 'Pacientes'),
  orders('orders', 'Encomendas');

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
    final description = section == ClinicSection.patients
        ? 'Encomenda ${row['orderId'] as String}'
        : '${row['specialty'] as String} · ${row['licenseNumber'] as String}';
    return ClinicEntry(id, name, description);
  }
}

class ClinicRepository {
  ClinicRepository(this.client);
  final Pi4ApiClient client;

  Future<List<ClinicEntry>> load(String token, ClinicSection section) async {
    final rows = <ClinicEntry>[];
    var cursor = 0;
    while (true) {
      final result = await client.send(
        'GET',
        section.path,
        token: token,
        query: {'limit': '100', 'cursor': cursor.toString()},
      );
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
        final body =
            jsonDecode(utf8.decode(result.bodyBytes)) as Map<String, dynamic>;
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
