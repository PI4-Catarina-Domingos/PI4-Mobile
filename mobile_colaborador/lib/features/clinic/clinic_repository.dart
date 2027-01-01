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

/// Only explicit links are valid for a future patient chart.
/// A historical name has no persistent patient ID and cannot be linked.
typedef WorkReference = ({String patientId, String orderId, String workId});

class ClinicEntry {
  const ClinicEntry(
    this.id,
    this.name,
    this.description, {
    this.doctor,
    this.status,
    this.createdAt,
    this.patientId,
    this.workCount,
    this.reference,
    this.gender,
    this.age,
    this.birthDate,
    this.phone,
    this.email,
    this.nif,
    this.notes,
    this.updatedAt,
  });
  final String? doctor, status, patientId;
  final String? gender, birthDate, phone, email, nif, notes;
  final int? age;
  final DateTime? createdAt, updatedAt;
  final int? workCount;
  final WorkReference? reference;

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
        doctor: doctor,
        status: status,
        createdAt: DateTime.tryParse(row['createdAt'] ?? ''),
        patientId: row['patient']['id'],
        workCount: count,
      );
    }
    final name = row['name'] as String;
    if (id.isEmpty || name.trim().isEmpty) throw const FormatException();
    if (section == ClinicSection.records) {
      final gender = row['gender'] as String?;
      final age = row['age'] is int ? row['age'] as int : null;
      final birthDate = row['birthDate'] as String?;
      final phone = row['phone'] as String?;
      final email = row['email'] as String?;
      final nif = row['nif'] as String?;
      final notes = row['notes'] as String?;
      final parts = <String>[
        if (gender != null && gender.trim().isNotEmpty) gender.trim(),
        if (age != null) '$age anos',
        if (nif != null && nif.trim().isNotEmpty) 'NIF ${nif.trim()}',
        if (phone != null && phone.trim().isNotEmpty) phone.trim(),
      ];
      return ClinicEntry(
        id,
        name,
        parts.isEmpty ? 'Ficha · $id' : parts.join(' · '),
        createdAt: DateTime.tryParse(row['createdAt'] ?? ''),
        gender: gender,
        age: age,
        birthDate: birthDate,
        phone: phone,
        email: email,
        nif: nif,
        notes: notes,
        updatedAt: DateTime.tryParse(row['updatedAt'] ?? ''),
      );
    }
    final description = section == ClinicSection.patients
        ? 'Encomenda ${row['orderId'] as String}'
        : '${row['specialty'] as String} · ${row['licenseNumber'] as String}';
    return ClinicEntry(
      id,
      name,
      description,
      createdAt: DateTime.tryParse(row['createdAt'] ?? ''),
    );
  }
}

class ClinicRepository {
  ClinicRepository(this.client);
  final Pi4ApiClient client;

  Future<ClinicOverview> overview(String token, String clinicId) async {
    final results = await Future.wait([
      _get(token, 'clinics/$clinicId'),
      _get(token, 'clinics/reports', query: {'clinicId': clinicId}),
    ]);
    final clinic = results.first['data'];
    final summary = results.last['data']['summary'];
    if (clinic['id'] != clinicId ||
        summary is! List ||
        summary.length != 1 ||
        summary.single['clinicId'] != clinicId) {
      throw const FormatException();
    }
    return ClinicOverview(clinic, summary.single);
  }

  Future<ClinicReport> report(
    String token,
    String clinicId, {
    DateTime? from,
    DateTime? to,
  }) async {
    final body = await _get(
      token,
      'clinics/reports',
      query: {
        'clinicId': clinicId,
        if (from != null) 'from': _dateOnly(from),
        if (to != null) 'to': _dateOnly(to),
      },
    );
    try {
      return ClinicReport.parse(body['data'] as Map<String, dynamic>, clinicId);
    } on Object {
      throw const ApiTransportError(
        'INVALID_RESPONSE',
        'Dados do relatório em formato inválido.',
      );
    }
  }

  Future<Map<String, dynamic>> person(
    String token,
    ClinicSection section,
    String id,
  ) async {
    if (section != ClinicSection.doctors && section != ClinicSection.records) {
      throw const FormatException();
    }
    final body = await _get(token, '${section.path}/$id');
    final item = section == ClinicSection.doctors
        ? body['data']['doctor']
        : body['data'];
    if (item['id'] != id || item['active'] != true) {
      throw const FormatException();
    }
    return item as Map<String, dynamic>;
  }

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
      if (order['id'] != id ||
          order['workCount'] != works.length ||
          works.any((w) => w['orderId'] != null && w['orderId'] != id)) {
        throw const FormatException();
      }
      final patient = order['patient']['id'] as String?;
      return [
        ClinicEntry.parse(order, ClinicSection.orders),
        for (final work in works)
          ClinicEntry(
            work['id'] as String,
            work['typeName'] as String,
            'Trabalho ${work['position']}',
            reference: patient == null
                ? null
                : (
                    patientId: patient,
                    orderId: id,
                    workId: work['id'] as String,
                  ),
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
    final rows = <String, ClinicEntry>{};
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
        for (final row in batch) {
          final item = ClinicEntry.parse(row, section);
          rows[item.id] = item;
        }
        final page = body['page'] as Map<String, dynamic>;
        if (page['hasMore'] == false) return rows.values.toList();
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

String _dateOnly(DateTime value) {
  String pad(int number) => number.toString().padLeft(2, '0');
  return '${value.year.toString().padLeft(4, '0')}-${pad(value.month)}-${pad(value.day)}';
}

class ClinicReport {
  const ClinicReport({
    required this.clinicId,
    required this.from,
    required this.to,
    required this.summary,
    required this.byWorkType,
    required this.monthly,
  });

  final String clinicId;
  final DateTime? from, to;
  final List<ClinicReportSummary> summary;
  final List<ClinicReportWorkType> byWorkType;
  final List<ClinicReportMonthly> monthly;

  factory ClinicReport.parse(Map<String, dynamic> row, String clinicId) {
    final filters = row['filters'] as Map<String, dynamic>;
    final summary = row['summary'] as List;
    final byWorkType = row['byWorkType'] as List;
    final monthly = row['monthly'] as List;
    final parsedSummary = [
      for (final item in summary)
        ClinicReportSummary.parse(item as Map<String, dynamic>),
    ];
    if (filters['clinicId'] != clinicId ||
        parsedSummary.any((item) => item.clinicId != clinicId)) {
      throw const FormatException();
    }
    return ClinicReport(
      clinicId: clinicId,
      from: DateTime.tryParse(filters['from'] ?? ''),
      to: DateTime.tryParse(filters['to'] ?? ''),
      summary: parsedSummary,
      byWorkType: [
        for (final item in byWorkType)
          ClinicReportWorkType.parse(item as Map<String, dynamic>, clinicId),
      ],
      monthly: [
        for (final item in monthly)
          ClinicReportMonthly.parse(item as Map<String, dynamic>, clinicId),
      ],
    );
  }
}

class ClinicReportSummary {
  const ClinicReportSummary({
    required this.clinicId,
    required this.clinicName,
    required this.totalOrders,
    required this.totalWorks,
    required this.distinctDoctors,
    required this.distinctPatients,
    required this.associatedUsers,
    required this.lastOrderAt,
  });

  final String clinicId, clinicName;
  final int totalOrders,
      totalWorks,
      distinctDoctors,
      distinctPatients,
      associatedUsers;
  final DateTime? lastOrderAt;

  factory ClinicReportSummary.parse(Map<String, dynamic> row) =>
      ClinicReportSummary(
        clinicId: row['clinicId'] as String,
        clinicName: row['clinicName'] as String,
        totalOrders: row['totalOrders'] as int,
        totalWorks: row['totalWorks'] as int,
        distinctDoctors: row['distinctDoctors'] as int,
        distinctPatients: row['distinctPatients'] as int,
        associatedUsers: row['associatedUsers'] as int,
        lastOrderAt: DateTime.tryParse(row['lastOrderAt'] ?? ''),
      );
}

class ClinicReportWorkType {
  const ClinicReportWorkType({
    required this.clinicId,
    required this.workType,
    required this.totalWorks,
  });

  final String clinicId, workType;
  final int totalWorks;

  factory ClinicReportWorkType.parse(
    Map<String, dynamic> row,
    String clinicId,
  ) {
    final parsed = ClinicReportWorkType(
      clinicId: row['clinicId'] as String,
      workType: row['workType'] as String,
      totalWorks: row['totalWorks'] as int,
    );
    if (parsed.clinicId != clinicId || parsed.workType.trim().isEmpty) {
      throw const FormatException();
    }
    return parsed;
  }
}

class ClinicReportMonthly {
  const ClinicReportMonthly({
    required this.clinicId,
    required this.month,
    required this.totalOrders,
    required this.totalWorks,
  });

  final String clinicId;
  final DateTime month;
  final int totalOrders, totalWorks;

  factory ClinicReportMonthly.parse(Map<String, dynamic> row, String clinicId) {
    // Django groups by calendar month. Older responses used a full timestamp.
    final value = row['month'] as String;
    final month = RegExp(r'^\d{4}-(0[1-9]|1[0-2])$').hasMatch(value)
        ? DateTime.parse('$value-01')
        : DateTime.tryParse(value);
    final parsed = ClinicReportMonthly(
      clinicId: row['clinicId'] as String,
      month: month ?? (throw const FormatException()),
      totalOrders: row['totalOrders'] as int,
      totalWorks: row['totalWorks'] as int,
    );
    if (parsed.clinicId != clinicId) throw const FormatException();
    return parsed;
  }
}

class ClinicOverview {
  const ClinicOverview(this.profile, this.summary);
  final Map<String, dynamic> profile, summary;
}
