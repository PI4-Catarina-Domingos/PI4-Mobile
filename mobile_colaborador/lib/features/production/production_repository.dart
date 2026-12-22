import 'dart:convert';

import '../../core/api_client.dart';

class ProductionCapabilities {
  const ProductionCapabilities({required this.available, this.reasonCode});

  final bool available;
  final String? reasonCode;

  factory ProductionCapabilities.fromJson(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['available'] is! bool ||
        (value['reasonCode'] != null && value['reasonCode'] is! String) ||
        (value['available'] == true &&
            value['reasonCode'] == 'PRODUCTION_NOT_CONFIGURED')) {
      throw const FormatException('Capacidades de produção inválidas.');
    }
    return ProductionCapabilities(
      available: value['available'] as bool,
      reasonCode: value['reasonCode'] as String?,
    );
  }
}

class WorkSummary {
  const WorkSummary({
    required this.id,
    required this.typeName,
    this.orderId,
    this.stageName,
    this.status,
    this.priority,
    this.dueDate,
    this.executionId,
    this.stageId,
    this.revision,
    this.assigneeId,
  });

  final String id;
  final String typeName;
  final String? orderId, stageName;
  final String? status;
  final String? priority;
  final DateTime? dueDate;
  final String? executionId;
  final String? stageId;
  final int? revision;
  final String? assigneeId;

  factory WorkSummary.fromJson(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['id'] is! String ||
        !RegExp(
          r'^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$',
          caseSensitive: false,
        ).hasMatch(value['id'] as String) ||
        value['typeName'] is! String ||
        (value['typeName'] as String).trim().isEmpty) {
      throw const FormatException('Resumo de trabalho inválido.');
    }
    final due = value['dueDate'];
    return WorkSummary(
      id: value['id'] as String,
      typeName: value['typeName'] as String,
      orderId: value['orderId'] as String?,
      stageName: value['stageName'] as String?,
      status: value['status'] as String?,
      priority: value['priority'] as String?,
      dueDate: due is String ? DateTime.tryParse(due) : null,
      executionId: value['executionId'] as String?,
      stageId: value['stageId'] as String?,
      revision: value['revision'] as int?,
      assigneeId: value['assigneeId'] as String?,
    );
  }
}

class ProductionStage {
  const ProductionStage({
    required this.id,
    required this.executionId,
    required this.position,
    required this.name,
    required this.status,
    required this.revision,
    this.assigneeId,
    this.assignedAt,
    this.startedAt,
    this.completedAt,
    this.pauseReason,
    this.pausedAt,
    this.activeSeconds,
  });

  final String id;
  final String executionId;
  final int position;
  final String name;
  final String status;
  final int revision;
  final String? assigneeId;
  final DateTime? assignedAt;
  final DateTime? startedAt;
  final DateTime? completedAt;
  final String? pauseReason;
  final DateTime? pausedAt;
  final int? activeSeconds;

  factory ProductionStage.fromJson(Object? snapshot, Object? execution) {
    if (snapshot is! Map<String, dynamic> ||
        execution is! Map<String, dynamic> ||
        snapshot['id'] is! String ||
        snapshot['name'] is! String ||
        snapshot['position'] is! int ||
        execution['stageId'] != snapshot['id'] ||
        execution['id'] is! String ||
        execution['status'] is! String ||
        execution['revision'] is! int) {
      throw const FormatException('Etapa de produção inválida.');
    }
    return ProductionStage(
      id: snapshot['id'] as String,
      executionId: execution['id'] as String,
      position: snapshot['position'] as int,
      name: snapshot['name'] as String,
      status: execution['status'] as String,
      revision: execution['revision'] as int,
      assigneeId: execution['assigneeId'] as String?,
      assignedAt: _date(execution['assignedAt']),
      startedAt: _date(execution['startedAt']),
      completedAt: _date(execution['completedAt']),
      pauseReason: execution['pauseReason'] as String?,
      pausedAt: _date(execution['pausedAt']),
      activeSeconds: execution['activeSeconds'] as int?,
    );
  }
}

class ProductionEvent {
  const ProductionEvent({
    required this.id,
    required this.actorId,
    required this.operation,
    required this.occurredAt,
    this.reason,
  });

  final String id;
  final String actorId;
  final String operation;
  final DateTime occurredAt;
  final String? reason;

  factory ProductionEvent.fromJson(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['id'] is! String ||
        value['actorId'] is! String ||
        value['operation'] is! String ||
        value['occurredAt'] is! String) {
      throw const FormatException('Evento de produção inválido.');
    }
    final occurredAt = DateTime.tryParse(value['occurredAt'] as String);
    if (occurredAt == null) {
      throw const FormatException('Data do evento inválida.');
    }
    return ProductionEvent(
      id: value['id'] as String,
      actorId: value['actorId'] as String,
      operation: value['operation'] as String,
      occurredAt: occurredAt,
      reason: value['reason'] as String?,
    );
  }
}

class ProductionWorkDetail {
  const ProductionWorkDetail({
    required this.id,
    required this.orderId,
    required this.typeName,
    required this.revision,
    required this.stages,
    required this.events,
    this.recipients = const {},
  });

  final String id;
  final String orderId;
  final String typeName;
  final int revision;
  final List<ProductionStage> stages;
  final List<ProductionEvent> events;
  final Map<String, String> recipients;

  factory ProductionWorkDetail.fromJson(
    Object? workValue,
    Object? stagesValue,
    Object? executionsValue,
    Object? eventsValue,
  ) {
    if (workValue is! Map<String, dynamic> ||
        stagesValue is! List ||
        executionsValue is! List ||
        eventsValue is! List ||
        workValue['id'] is! String ||
        workValue['orderId'] is! String ||
        workValue['typeName'] is! String ||
        workValue['revision'] is! int) {
      throw const FormatException('Detalhe de trabalho inválido.');
    }
    final executions = <String, Object?>{};
    for (final execution in executionsValue) {
      if (execution is! Map<String, dynamic> ||
          execution['stageId'] is! String) {
        throw const FormatException('Execução de etapa inválida.');
      }
      executions[execution['stageId'] as String] = execution;
    }
    final stages = stagesValue
        .map((snapshot) {
          if (snapshot is! Map<String, dynamic> || snapshot['id'] is! String) {
            throw const FormatException('Snapshot de etapa inválido.');
          }
          return ProductionStage.fromJson(
            snapshot,
            executions[snapshot['id'] as String],
          );
        })
        .toList(growable: false);
    return ProductionWorkDetail(
      id: workValue['id'] as String,
      orderId: workValue['orderId'] as String,
      typeName: workValue['typeName'] as String,
      revision: workValue['revision'] as int,
      stages: List.unmodifiable(stages),
      events: List.unmodifiable(eventsValue.map(ProductionEvent.fromJson)),
      recipients: Map.unmodifiable({
        for (final recipient in (workValue['recipients'] as List? ?? const []))
          recipient['id'] as String: recipient['name'] as String,
      }),
    );
  }
}

DateTime? _date(Object? value) {
  if (value == null) return null;
  if (value is! String) throw const FormatException('Data inválida.');
  final parsed = DateTime.tryParse(value);
  if (parsed == null) throw const FormatException('Data inválida.');
  return parsed;
}

class WorkQueuePage {
  const WorkQueuePage({
    required this.items,
    required this.hasMore,
    this.nextCursor,
  });

  final List<WorkSummary> items;
  final bool hasMore;
  final String? nextCursor;

  factory WorkQueuePage.fromJson(Map<String, dynamic> body) {
    final data = body['data'];
    final page = body['page'];
    if (data is! List ||
        page is! Map<String, dynamic> ||
        page['hasMore'] is! bool) {
      throw const FormatException('Página de trabalhos inválida.');
    }
    final hasMore = page['hasMore'] as bool;
    final nextCursor = page['nextCursor'];
    if (hasMore
        ? data.isEmpty || nextCursor is! String || nextCursor.isEmpty
        : nextCursor != null) {
      throw const FormatException('Página de trabalhos incompleta.');
    }
    return WorkQueuePage(
      items: List.unmodifiable(data.map(WorkSummary.fromJson)),
      hasMore: hasMore,
      nextCursor: nextCursor as String?,
    );
  }

  WorkQueuePage append(WorkQueuePage next) => WorkQueuePage(
    items: List.unmodifiable(
      {
        for (final row in [...items, ...next.items]) row.id: row,
      }.values,
    ),
    hasMore: next.hasMore,
    nextCursor: next.nextCursor,
  );
}

class WorkQueues {
  const WorkQueues({required this.assigned, required this.available});

  final WorkQueuePage assigned;
  final WorkQueuePage available;

  bool get isEmpty =>
      assigned.items.isEmpty &&
      available.items.isEmpty &&
      !assigned.hasMore &&
      !available.hasMore;
}

enum ProductionFailure {
  sessionExpired,
  accessDenied,
  conflict,
  notFound,
  validation,
  communication,
}

abstract interface class ProductionRepository {
  Future<ProductionCapabilities> capabilities(String token);
  Future<WorkQueues> queues(
    String token, {
    String? query,
    String? type,
    String? stage,
    String sort = 'id',
  });
  Future<WorkQueuePage> queue(
    String token, {
    required String assignee,
    String? status,
    String? query,
    String? type,
    String? stage,
    String sort = 'id',
    String? cursor,
  });
  Future<ProductionWorkDetail> work(String token, String workId);
  Future<void> command(String token, String workId, Map<String, Object?> data);
}

class ApiProductionRepository implements ProductionRepository {
  const ApiProductionRepository(this._api);

  final Pi4ApiClient _api;

  @override
  Future<ProductionCapabilities> capabilities(String token) async {
    final body = await _get('works/capabilities', token);
    try {
      return ProductionCapabilities.fromJson(body['data']);
    } on FormatException {
      throw ProductionFailure.communication;
    }
  }

  @override
  Future<WorkQueues> queues(
    String token, {
    String? query,
    String? type,
    String? stage,
    String sort = 'id',
  }) async {
    final pages = await Future.wait([
      queue(
        token,
        assignee: 'me',
        query: query,
        type: type,
        stage: stage,
        sort: sort,
      ),
      queue(
        token,
        assignee: 'unassigned',
        status: 'AVAILABLE',
        query: query,
        type: type,
        stage: stage,
        sort: sort,
      ),
    ]);
    return WorkQueues(assigned: pages[0], available: pages[1]);
  }

  @override
  Future<WorkQueuePage> queue(
    String token, {
    required String assignee,
    String? status,
    String? query,
    String? type,
    String? stage,
    String sort = 'id',
    String? cursor,
  }) async {
    final parameters = <String, String>{
      'assignee': assignee,
      'limit': '20',
      'sort': sort,
    };
    if (status != null) parameters['status'] = status;
    if (query != null && query.trim().isNotEmpty) {
      parameters['q'] = query.trim();
    }
    if (type != null && type.trim().isNotEmpty) {
      parameters['type'] = type.trim();
    }
    if (stage != null && stage.trim().isNotEmpty) {
      parameters['stage'] = stage.trim();
    }
    if (cursor != null) parameters['cursor'] = cursor;
    final body = await _get('works', token, query: parameters);
    try {
      return WorkQueuePage.fromJson(body);
    } on FormatException {
      throw ProductionFailure.communication;
    } on TypeError {
      throw ProductionFailure.communication;
    }
  }

  Future<Map<String, dynamic>> _history(String token, String workId) async {
    final events = <String, dynamic>{};
    var cursor = 0;
    while (true) {
      final page = await _get(
        'works/$workId/events',
        token,
        query: {'limit': '100', 'cursor': '$cursor'},
      );
      final meta = page['page'];
      final rows = page['data'];
      if (rows is! List || meta is! Map || meta['hasMore'] is! bool) {
        throw ProductionFailure.communication;
      }
      for (final row in rows) {
        if (row is! Map || row['id'] is! String) {
          throw ProductionFailure.communication;
        }
        events[row['id'] as String] = row;
      }
      if (meta['hasMore'] == false) return {'data': events.values.toList()};
      final next = int.tryParse('${meta['nextCursor']}');
      if (rows.isEmpty || next == null || next <= cursor) {
        throw ProductionFailure.communication;
      }
      cursor = next;
    }
  }

  @override
  Future<ProductionWorkDetail> work(String token, String workId) async {
    final responses = await Future.wait([
      _get('works/$workId', token),
      _get('works/$workId/stages', token),
      _get('works/$workId/executions', token),
      _history(token, workId),
    ]);
    try {
      return ProductionWorkDetail.fromJson(
        responses[0]['data'],
        responses[1]['data'],
        responses[2]['data'],
        responses[3]['data'],
      );
    } on FormatException {
      throw ProductionFailure.communication;
    } on TypeError {
      throw ProductionFailure.communication;
    }
  }

  @override
  Future<void> command(
    String token,
    String workId,
    Map<String, Object?> data,
  ) async {
    try {
      final response = await _api.send(
        'POST',
        'works/$workId/execution-commands',
        data: data,
        token: token,
      );
      if (response.statusCode == 401) throw ProductionFailure.sessionExpired;
      if (response.statusCode == 403) throw ProductionFailure.accessDenied;
      if (response.statusCode == 404) throw ProductionFailure.notFound;
      if (response.statusCode == 409) throw ProductionFailure.conflict;
      if (response.statusCode == 422) throw ProductionFailure.validation;
      if (response.statusCode != 200) throw ProductionFailure.communication;
    } on ApiTransportError {
      throw ProductionFailure.communication;
    }
  }

  Future<Map<String, dynamic>> _get(
    String path,
    String token, {
    Map<String, String>? query,
  }) async {
    try {
      final response = await _api.send('GET', path, query: query, token: token);
      if (response.statusCode == 401) throw ProductionFailure.sessionExpired;
      if (response.statusCode == 403) throw ProductionFailure.accessDenied;
      if (response.statusCode == 404) throw ProductionFailure.notFound;
      if (response.statusCode != 200) throw ProductionFailure.communication;
      final body = jsonDecode(utf8.decode(response.bodyBytes));
      if (body is! Map<String, dynamic>) throw ProductionFailure.communication;
      return body;
    } on ApiTransportError {
      throw ProductionFailure.communication;
    } on FormatException {
      throw ProductionFailure.communication;
    }
  }
}
