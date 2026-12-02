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
    this.status,
    this.priority,
    this.dueDate,
  });

  final String id;
  final String typeName;
  final String? status;
  final String? priority;
  final DateTime? dueDate;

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
      status: value['status'] as String?,
      priority: value['priority'] as String?,
      dueDate: due is String ? DateTime.tryParse(due) : null,
    );
  }
}

class WorkQueuePage {
  const WorkQueuePage({required this.items, required this.hasMore});

  final List<WorkSummary> items;
  final bool hasMore;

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
    );
  }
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

enum ProductionFailure { sessionExpired, accessDenied, communication }

abstract interface class ProductionRepository {
  Future<ProductionCapabilities> capabilities(String token);
  Future<WorkQueues> queues(String token);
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
  Future<WorkQueues> queues(String token) async {
    // O Workspace chama estas rotas candidatas apenas quando a API confirma
    // capacidades de produção. Nenhuma rota administrativa é usada.
    final pages = await Future.wait([
      _get('works', token, query: {'assignee': 'me', 'limit': '20'}),
      _get(
        'works',
        token,
        query: {'assignee': 'unassigned', 'status': 'AVAILABLE', 'limit': '20'},
      ),
    ]);
    try {
      return WorkQueues(
        assigned: WorkQueuePage.fromJson(pages[0]),
        available: WorkQueuePage.fromJson(pages[1]),
      );
    } on FormatException {
      throw ProductionFailure.communication;
    } on TypeError {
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
