import 'dart:convert';

import 'package:flutter/material.dart';

import 'api_client.dart';

enum ToothStatus {
  intervened('INTERVENED', 'Intervencionado', Color(0xff8c5a1b), Color(0xfff6e7ce)),
  planned('PLANNED', 'Planeado', Color(0xff1d4f91), Color(0xffe3eefd)),
  missing('MISSING', 'Ausente', Color(0xff8c2f39), Color(0xfffbe6e8)),
  completed('COMPLETED', 'Concluído', Color(0xff286043), Color(0xffe5f3ea));

  const ToothStatus(this.wire, this.label, this.foreground, this.background);

  final String wire;
  final String label;
  final Color foreground;
  final Color background;

  static ToothStatus fromWire(String? value) => values.firstWhere(
    (item) => item.wire == value,
    orElse: () => ToothStatus.intervened,
  );
}

class OdontogramCapabilities {
  const OdontogramCapabilities({
    required this.patientRecords,
    required this.patientDetails,
    required this.odontogram,
    this.odontogramWritesEnabled = false,
  });

  const OdontogramCapabilities.disabled()
    : patientRecords = false,
      patientDetails = false,
      odontogram = false,
      odontogramWritesEnabled = false;

  final bool patientRecords;
  final bool patientDetails;
  final bool odontogram;
  final bool odontogramWritesEnabled;

  factory OdontogramCapabilities.fromJson(Object? value) {
    if (value is! Map<String, dynamic>) {
      throw const FormatException('Capacidades de odontograma inválidas.');
    }
    return OdontogramCapabilities(
      patientRecords: value['patientRecords'] == true,
      patientDetails: value['patientDetails'] == true,
      odontogram: value['odontogram'] == true,
      odontogramWritesEnabled: value['odontogramWritesEnabled'] == true,
    );
  }
}

class PatientTooth {
  const PatientTooth({
    required this.fdiCode,
    required this.status,
    required this.dentition,
    required this.arch,
    this.notes,
    this.updatedAt,
  });

  final int fdiCode;
  final ToothStatus status;
  final String dentition;
  final String arch;
  final String? notes;
  final DateTime? updatedAt;

  factory PatientTooth.fromJson(Object? value) {
    if (value is! Map<String, dynamic> || value['fdiCode'] is! int) {
      throw const FormatException('Dente do paciente inválido.');
    }
    final rawUpdated = value['updatedAt'];
    return PatientTooth(
      fdiCode: value['fdiCode'] as int,
      status: ToothStatus.fromWire(value['status'] as String?),
      dentition: value['dentition'] as String? ?? 'PERMANENT',
      arch: value['arch'] as String? ?? 'UPPER',
      notes: value['notes'] as String?,
      updatedAt: rawUpdated is String ? DateTime.tryParse(rawUpdated) : null,
    );
  }
}

class WorkToothRef {
  const WorkToothRef({
    required this.workId,
    required this.typeName,
    required this.orderId,
    required this.fdiCode,
    this.notes,
  });

  final String workId;
  final String typeName;
  final String orderId;
  final int fdiCode;
  final String? notes;

  factory WorkToothRef.fromJson(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['workId'] is! String ||
        value['typeName'] is! String ||
        value['orderId'] is! String ||
        value['fdiCode'] is! int) {
      throw const FormatException('Referência de trabalho do dente inválida.');
    }
    return WorkToothRef(
      workId: value['workId'] as String,
      typeName: value['typeName'] as String,
      orderId: value['orderId'] as String,
      fdiCode: value['fdiCode'] as int,
      notes: value['notes'] as String?,
    );
  }
}

class PatientOdontogramData {
  const PatientOdontogramData({
    required this.patientId,
    required this.teeth,
    required this.workTeeth,
  });

  final String patientId;
  final List<PatientTooth> teeth;
  final List<WorkToothRef> workTeeth;

  factory PatientOdontogramData.fromJson(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['patientId'] is! String ||
        value['teeth'] is! List ||
        value['workTeeth'] is! List) {
      throw const FormatException('Odontograma do paciente inválido.');
    }
    return PatientOdontogramData(
      patientId: value['patientId'] as String,
      teeth: List.unmodifiable((value['teeth'] as List).map(PatientTooth.fromJson)),
      workTeeth: List.unmodifiable(
        (value['workTeeth'] as List).map(WorkToothRef.fromJson),
      ),
    );
  }
}

class WorkTooth {
  const WorkTooth({
    required this.fdiCode,
    this.notes,
    this.dentition = 'PERMANENT',
    this.arch = 'UPPER',
  });

  final int fdiCode;
  final String? notes;
  final String dentition;
  final String arch;

  WorkTooth copyWith({String? notes, bool clearNotes = false}) => WorkTooth(
    fdiCode: fdiCode,
    notes: clearNotes ? null : (notes ?? this.notes),
    dentition: dentition,
    arch: arch,
  );

  Map<String, Object?> toJson() => {
    'fdiCode': fdiCode,
    if (notes != null && notes!.trim().isNotEmpty) 'notes': notes!.trim(),
  };

  factory WorkTooth.fromJson(Object? value) {
    if (value is! Map<String, dynamic> || value['fdiCode'] is! int) {
      throw const FormatException('Dente do trabalho inválido.');
    }
    return WorkTooth(
      fdiCode: value['fdiCode'] as int,
      notes: value['notes'] as String?,
      dentition: value['dentition'] as String? ?? 'PERMANENT',
      arch: value['arch'] as String? ?? 'UPPER',
    );
  }
}

class WorkOdontogramData {
  const WorkOdontogramData({required this.workId, required this.teeth});

  final String workId;
  final List<WorkTooth> teeth;

  factory WorkOdontogramData.fromJson(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['workId'] is! String ||
        value['teeth'] is! List) {
      throw const FormatException('Odontograma do trabalho inválido.');
    }
    return WorkOdontogramData(
      workId: value['workId'] as String,
      teeth: List.unmodifiable((value['teeth'] as List).map(WorkTooth.fromJson)),
    );
  }
}

class OdontogramRepository {
  const OdontogramRepository(this._api);

  final Pi4ApiClient _api;

  Future<OdontogramCapabilities> capabilities(String token) async {
    final response = await _api.send('GET', 'odontogram/capabilities', token: token);
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw const ApiTransportError(
        'UNAUTHENTICATED',
        'A sessão deixou de ser válida.',
      );
    }
    if (response.statusCode == 404 ||
        response.statusCode == 501 ||
        response.statusCode == 503) {
      return const OdontogramCapabilities.disabled();
    }
    if (response.statusCode != 200) {
      return const OdontogramCapabilities.disabled();
    }
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map<String, dynamic>) {
        return const OdontogramCapabilities.disabled();
      }
      return OdontogramCapabilities.fromJson(decoded['data']);
    } on Object {
      return const OdontogramCapabilities.disabled();
    }
  }

  Future<PatientOdontogramData> patientOdontogram(
    String token,
    String patientId,
  ) async {
    final response = await _api.send(
      'GET',
      'patient-records/$patientId/odontogram',
      token: token,
    );
    return _decodeData(response, PatientOdontogramData.fromJson);
  }

  Future<WorkOdontogramData> workOdontogram(
    String token,
    String workId,
  ) async {
    final response = await _api.send(
      'GET',
      'works/$workId/odontogram',
      token: token,
    );
    return _decodeData(response, WorkOdontogramData.fromJson);
  }

  Future<WorkOdontogramData> saveWorkOdontogram(
    String token,
    String workId,
    List<WorkTooth> teeth,
  ) async {
    final response = await _api.send(
      'PUT',
      'works/$workId/odontogram',
      token: token,
      data: {
        'teeth': [for (final item in teeth) item.toJson()],
      },
    );
    return _decodeData(response, WorkOdontogramData.fromJson);
  }

  T _decodeData<T>(dynamic response, T Function(Object? data) parse) {
    final code = response.statusCode as int;
    if (code == 401 || code == 403) {
      throw const ApiTransportError(
        'UNAUTHENTICATED',
        'A sessão deixou de ser válida.',
      );
    }
    if (code == 409) {
      throw const ApiTransportError(
        'CONFLICT',
        'A encomenda já foi aceite e o odontograma não pode ser alterado.',
      );
    }
    if (code == 422 || code == 400) {
      throw const ApiTransportError(
        'VALIDATION',
        'Dados do odontograma inválidos.',
      );
    }
    if (code == 503 || code == 501) {
      throw const ApiTransportError(
        'NOT_CONFIGURED',
        'O odontograma ainda não está ativado na base de dados.',
      );
    }
    if (code == 404) {
      throw const ApiTransportError(
        'NOT_FOUND',
        'Odontograma não encontrado.',
      );
    }
    if (code != 200) {
      throw const ApiTransportError(
        'UNAVAILABLE',
        'Não foi possível carregar o odontograma.',
      );
    }
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map<String, dynamic>) throw const FormatException();
      return parse(decoded['data']);
    } on Object {
      throw const ApiTransportError(
        'INVALID_RESPONSE',
        'Dados do odontograma em formato inválido.',
      );
    }
  }
}
