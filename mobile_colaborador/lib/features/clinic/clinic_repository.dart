import 'dart:convert';

import '../../core/api_client.dart';

class ClinicEntry {
  const ClinicEntry(this.id, this.name, this.description);

  final String id;
  final String name;
  final String description;

  factory ClinicEntry.parse(Map<String, dynamic> row, bool patients) {
    final id = row['id'] as String;
    final name = row['name'] as String;
    if (id.isEmpty || name.trim().isEmpty) throw const FormatException();
    final description = patients
        ? 'Encomenda ${row['orderId'] as String}'
        : '${row['specialty'] as String} · ${row['licenseNumber'] as String}';
    return ClinicEntry(id, name, description);
  }
}

class ClinicRepository {
  ClinicRepository(this.client);
  final Pi4ApiClient client;

  Future<List<ClinicEntry>> load(String token, {required bool patients}) async {
    final rows = <ClinicEntry>[];
    var cursor = 0;
    while (true) {
      final result = await client.send(
        'GET',
        patients ? 'patients' : 'mobile/clinic/doctors',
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
            (patients ? body['data'] : body['data']['doctors']) as List;
        rows.addAll(batch.map((row) => ClinicEntry.parse(row, patients)));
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
