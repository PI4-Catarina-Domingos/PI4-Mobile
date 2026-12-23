import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;

import '../../core/api_client.dart';

enum CollaborationFailure {
  sessionExpired,
  accessDenied,
  notFound,
  conflict,
  validation,
  communication,
}

class WorkNote {
  const WorkNote({
    required this.id,
    required this.authorName,
    required this.content,
    required this.createdAt,
  });

  final String id;
  final String authorName;
  final String content;
  final DateTime createdAt;

  factory WorkNote.fromJson(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['id'] is! String ||
        value['authorName'] is! String ||
        value['content'] is! String ||
        value['createdAt'] is! String) {
      throw const FormatException('Nota de trabalho inválida.');
    }
    final createdAt = DateTime.tryParse(value['createdAt'] as String);
    if (createdAt == null) {
      throw const FormatException('Data da nota inválida.');
    }
    return WorkNote(
      id: value['id'] as String,
      authorName: value['authorName'] as String,
      content: value['content'] as String,
      createdAt: createdAt,
    );
  }
}

class WorkDocument {
  const WorkDocument({
    required this.id,
    required this.name,
    required this.mediaType,
    required this.sizeBytes,
    required this.createdAt,
  });

  final String id;
  final String name;
  final String mediaType;
  final int sizeBytes;
  final DateTime createdAt;

  factory WorkDocument.fromJson(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['id'] is! String ||
        value['name'] is! String ||
        value['mediaType'] is! String ||
        value['sizeBytes'] is! int ||
        value['createdAt'] is! String) {
      throw const FormatException('Documento de trabalho inválido.');
    }
    final createdAt = DateTime.tryParse(value['createdAt'] as String);
    if (createdAt == null) {
      throw const FormatException('Data do documento inválida.');
    }
    return WorkDocument(
      id: value['id'] as String,
      name: value['name'] as String,
      mediaType: value['mediaType'] as String,
      sizeBytes: value['sizeBytes'] as int,
      createdAt: createdAt,
    );
  }
}

class WorkNotification {
  const WorkNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.workId,
    required this.createdAt,
    this.stageId,
    this.readAt,
  });

  final String id;
  final String type;
  final String title;
  final String workId;
  final String? stageId;
  final DateTime createdAt;
  final DateTime? readAt;

  bool get isRead => readAt != null;

  factory WorkNotification.fromJson(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['id'] is! String ||
        value['type'] is! String ||
        value['title'] is! String ||
        value['workId'] is! String ||
        value['createdAt'] is! String ||
        (value['stageId'] != null && value['stageId'] is! String) ||
        (value['readAt'] != null && value['readAt'] is! String)) {
      throw const FormatException('Notificação inválida.');
    }
    final createdAt = DateTime.tryParse(value['createdAt'] as String);
    final readAt = value['readAt'] == null
        ? null
        : DateTime.tryParse(value['readAt'] as String);
    if (createdAt == null || (value['readAt'] != null && readAt == null)) {
      throw const FormatException('Data da notificação inválida.');
    }
    return WorkNotification(
      id: value['id'] as String,
      type: value['type'] as String,
      title: value['title'] as String,
      workId: value['workId'] as String,
      stageId: value['stageId'] as String?,
      createdAt: createdAt,
      readAt: readAt,
    );
  }
}

class NotificationPage {
  const NotificationPage({
    required this.items,
    required this.unreadCount,
    required this.hasMore,
    this.nextCursor,
  });

  final List<WorkNotification> items;
  final int unreadCount;
  final bool hasMore;
  final String? nextCursor;

  factory NotificationPage.fromJson(Map<String, dynamic> body) {
    final data = body['data'];
    final unreadCount = body['unreadCount'];
    final page = body['page'];
    if (data is! List ||
        unreadCount is! int ||
        unreadCount < 0 ||
        page is! Map<String, dynamic> ||
        page['hasMore'] is! bool) {
      throw const FormatException('Página de notificações inválida.');
    }
    final hasMore = page['hasMore'] as bool;
    final nextCursor = page['nextCursor'];
    if (hasMore
        ? data.isEmpty || nextCursor is! String || nextCursor.isEmpty
        : nextCursor != null) {
      throw const FormatException('Paginação de notificações inválida.');
    }
    return NotificationPage(
      items: List.unmodifiable(data.map(WorkNotification.fromJson)),
      unreadCount: unreadCount,
      hasMore: hasMore,
      nextCursor: nextCursor as String?,
    );
  }

  NotificationPage append(NotificationPage next) => NotificationPage(
    items: List.unmodifiable([...items, ...next.items]),
    unreadCount: next.unreadCount,
    hasMore: next.hasMore,
    nextCursor: next.nextCursor,
  );
}

abstract interface class CollaborationRepository {
  Future<List<WorkNote>> notes(String token, String workId);
  Future<void> addNote(String token, String workId, String content);
  Future<List<WorkDocument>> documents(String token, String workId);
  Future<void> uploadDocument(
    String token,
    String workId,
    String fileName,
    Uint8List bytes,
  );
  Future<bool> downloadDocument(
    String token,
    String workId,
    WorkDocument document,
  );
  Future<NotificationPage> notifications(String token, {String? cursor});
  Future<void> markNotificationRead(String token, String id);
  Future<void> markAllNotificationsRead(String token);
}

class ApiCollaborationRepository implements CollaborationRepository {
  const ApiCollaborationRepository(this._api);

  static const maxDocumentBytes = 50 * 1024 * 1024;
  static const documentTypes = {
    'pdf': 'application/pdf',
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'png': 'image/png',
    'stl': 'model/stl',
  };

  static String? _documentType(String name) {
    final point = name.lastIndexOf('.');
    if (point <= 0 ||
        name.length > 255 ||
        RegExp(r'[/\\\x00-\x1f\x7f]').hasMatch(name)) {
      return null;
    }
    return documentTypes[name.substring(point + 1).toLowerCase()];
  }

  static Future<Uint8List> readDocument(Stream<Uint8List> chunks) async {
    try {
      final bytes = await readBoundedBytes(chunks, maxDocumentBytes);
      if (bytes.isEmpty) throw CollaborationFailure.validation;
      return bytes;
    } on ApiTransportError {
      throw CollaborationFailure.validation;
    }
  }

  final Pi4ApiClient _api;

  Future<List<dynamic>> _all(String path, String token) async {
    final items = <dynamic>[];
    var offset = 0;
    while (true) {
      final body = await _get(
        path,
        token,
        query: {'limit': '100', 'cursor': '$offset'},
      );
      final data = body['data'];
      if (data is! List) throw const FormatException();
      items.addAll(data);
      final page = body['page'] as Map<String, dynamic>?;
      if (page == null || page['hasMore'] == false) return items;
      final next = int.tryParse(page['nextCursor'] as String);
      if (next == null || next <= offset || data.isEmpty) {
        throw const FormatException();
      }
      offset = next;
    }
  }

  @override
  Future<List<WorkNote>> notes(String token, String workId) async {
    try {
      final data = await _all('works/$workId/notes', token);
      return List.unmodifiable(data.map(WorkNote.fromJson));
    } on FormatException {
      throw CollaborationFailure.communication;
    } on TypeError {
      throw CollaborationFailure.communication;
    }
  }

  @override
  Future<void> addNote(String token, String workId, String content) async {
    final response = await _send(
      'POST',
      'works/$workId/notes',
      token: token,
      data: {'content': content},
    );
    if (response.statusCode != 201) _throwForStatus(response.statusCode);
  }

  @override
  Future<List<WorkDocument>> documents(String token, String workId) async {
    try {
      final data = await _all('works/$workId/documents', token);
      return List.unmodifiable(data.map(WorkDocument.fromJson));
    } on FormatException {
      throw CollaborationFailure.communication;
    } on TypeError {
      throw CollaborationFailure.communication;
    }
  }

  @override
  Future<void> uploadDocument(
    String token,
    String workId,
    String fileName,
    Uint8List bytes,
  ) async {
    if (_documentType(fileName) == null ||
        bytes.isEmpty ||
        bytes.length > maxDocumentBytes) {
      throw CollaborationFailure.validation;
    }
    try {
      final response = await _api.upload(
        'works/$workId/documents',
        token: token,
        fieldName: 'file',
        fileName: fileName,
        bytes: bytes,
      );
      if (response.statusCode != 201) _throwForStatus(response.statusCode);
    } on ApiTransportError {
      throw CollaborationFailure.communication;
    }
  }

  @override
  Future<bool> downloadDocument(
    String token,
    String workId,
    WorkDocument document,
  ) async {
    if (document.sizeBytes <= 0 ||
        document.sizeBytes > maxDocumentBytes ||
        _documentType(document.name) != document.mediaType) {
      throw CollaborationFailure.validation;
    }
    final response = await _send(
      'GET',
      'works/$workId/documents/${document.id}',
      token: token,
      maxResponseBytes: document.sizeBytes,
    );
    if (response.statusCode != 200) _throwForStatus(response.statusCode);
    if (response.bodyBytes.length != document.sizeBytes ||
        response.headers['content-type']
                ?.split(';')
                .first
                .trim()
                .toLowerCase() !=
            document.mediaType) {
      throw CollaborationFailure.communication;
    }
    try {
      return await FilePickerSave.save(
        document.name,
        response.bodyBytes,
        document.mediaType,
      );
    } on Object {
      throw CollaborationFailure.communication;
    }
  }

  @override
  Future<NotificationPage> notifications(String token, {String? cursor}) async {
    final body = await _get(
      'notifications',
      token,
      query: {'limit': '20', 'cursor': ?cursor},
    );
    try {
      return NotificationPage.fromJson(body);
    } on FormatException {
      throw CollaborationFailure.communication;
    } on TypeError {
      throw CollaborationFailure.communication;
    }
  }

  @override
  Future<void> markNotificationRead(String token, String id) async {
    final response = await _send(
      'POST',
      'notifications/$id/read',
      token: token,
    );
    if (response.statusCode != 200) _throwForStatus(response.statusCode);
  }

  @override
  Future<void> markAllNotificationsRead(String token) async {
    final response = await _send(
      'POST',
      'notifications/read-all',
      token: token,
    );
    if (response.statusCode != 200) _throwForStatus(response.statusCode);
  }

  Future<Map<String, dynamic>> _get(
    String path,
    String token, {
    Map<String, String>? query,
  }) async {
    final response = await _send('GET', path, token: token, query: query);
    if (response.statusCode != 200) _throwForStatus(response.statusCode);
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic>) return decoded;
    } on FormatException {
      throw CollaborationFailure.communication;
    }
    throw CollaborationFailure.communication;
  }

  Future<http.Response> _send(
    String method,
    String path, {
    required String token,
    Map<String, Object?>? data,
    Map<String, String>? query,
    int? maxResponseBytes,
  }) async {
    try {
      return await _api.send(
        method,
        path,
        token: token,
        data: data,
        query: query,
        maxResponseBytes: maxResponseBytes,
      );
    } on ApiTransportError {
      throw CollaborationFailure.communication;
    }
  }

  Never _throwForStatus(int statusCode) {
    if (statusCode == 401) throw CollaborationFailure.sessionExpired;
    if (statusCode == 403) throw CollaborationFailure.accessDenied;
    if (statusCode == 404) throw CollaborationFailure.notFound;
    if (statusCode == 409) throw CollaborationFailure.conflict;
    if (statusCode == 413 || statusCode == 422) {
      throw CollaborationFailure.validation;
    }
    throw CollaborationFailure.communication;
  }
}

abstract final class FilePickerSave {
  static Future<bool> save(
    String name,
    Uint8List bytes,
    String mediaType,
  ) async {
    final saved = await FilePicker.saveFile(
      fileName: name,
      bytes: bytes,
      mimeType: mediaType,
      dialogTitle: 'Guardar documento privado',
    );
    return saved != null;
  }
}
