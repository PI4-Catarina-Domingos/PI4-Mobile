import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile_colaborador/core/api_client.dart';
import 'package:mobile_colaborador/features/workspace/collaboration_repository.dart';

const workId = '33333333-3333-4333-8333-333333333333';
const notificationId = '55555555-5555-4555-8555-555555555555';

http.Response json(Map<String, Object?> body, [int status = 200]) =>
    http.Response(jsonEncode(body), status);

void main() {
  test('uses private work collaboration and notification contracts', () async {
    final requests = <http.BaseRequest>[];
    final client = MockClient((request) async {
      requests.add(request);
      if (request.url.path.endsWith('/notes') && request.method == 'GET') {
        return json({
          'data': [
            {
              'id': notificationId,
              'workId': workId,
              'stageId': null,
              'authorId': '66666666-6666-4666-8666-666666666666',
              'authorName': 'Rita Valente',
              'content': 'Inspecionar encaixe.',
              'createdAt': '2026-12-03T10:00:00Z',
            },
          ],
        });
      }
      if (request.url.path.endsWith('/notes')) {
        expect(request.method, 'POST');
        expect(request.headers['authorization'], 'Bearer session-token');
        expect(jsonDecode(request.body), {'content': 'Nota de acompanhamento'});
        return json({'data': {}}, 201);
      }
      if (request.url.path.endsWith('/documents') && request.method == 'POST') {
        expect(request.headers['authorization'], 'Bearer session-token');
        expect(
          request.headers['content-type'],
          startsWith('multipart/form-data; boundary='),
        );
        return json({'data': {}}, 201);
      }
      if (request.url.path.endsWith('/documents')) {
        return json({
          'data': [
            {
              'id': notificationId,
              'workId': workId,
              'stageId': null,
              'authorId': '66666666-6666-4666-8666-666666666666',
              'authorName': 'Rita Valente',
              'name': 'scan.pdf',
              'mediaType': 'application/pdf',
              'sizeBytes': 8,
              'createdAt': '2026-12-03T10:00:00Z',
              'downloadUrl': '/api/v1/works/$workId/documents/$notificationId',
            },
          ],
        });
      }
      if (request.url.path.endsWith('/notifications')) {
        return json({
          'data': [
            {
              'id': notificationId,
              'type': 'NOTE_ADDED',
              'title': 'Nova nota no trabalho',
              'workId': workId,
              'stageId': null,
              'createdAt': '2026-12-03T10:00:00Z',
              'readAt': null,
            },
          ],
          'page': {'limit': 20, 'hasMore': false, 'nextCursor': null},
          'unreadCount': 1,
        });
      }
      if (request.url.path.endsWith('/read-all')) {
        return json({
          'data': {'updatedCount': 1},
        });
      }
      if (request.url.path.endsWith('/$notificationId/read')) {
        return json({
          'data': {'id': notificationId, 'read': true},
        });
      }
      return http.Response('', 404);
    });
    final api = Pi4ApiClient(
      baseUrl: 'http://127.0.0.1/api/v1',
      client: client,
    );
    final repository = ApiCollaborationRepository(api);

    final notes = await repository.notes('session-token', workId);
    expect(notes.single.content, 'Inspecionar encaixe.');
    await repository.addNote('session-token', workId, 'Nota de acompanhamento');
    final documents = await repository.documents('session-token', workId);
    expect(documents.single.name, 'scan.pdf');
    await repository.uploadDocument(
      'session-token',
      workId,
      'scan.pdf',
      Uint8List.fromList(List<int>.filled(8, 1)),
    );
    final notifications = await repository.notifications('session-token');
    expect(notifications.unreadCount, 1);
    expect(notifications.items.single.isRead, isFalse);
    expect(notifications.hasMore, isFalse);
    await repository.markNotificationRead('session-token', notificationId);
    await repository.markAllNotificationsRead('session-token');

    expect(
      requests.map((request) => request.url.path),
      containsAll([
        '/api/v1/works/$workId/notes',
        '/api/v1/works/$workId/documents',
        '/api/v1/notifications',
        '/api/v1/notifications/$notificationId/read',
        '/api/v1/notifications/read-all',
      ]),
    );
    api.dispose();
    client.close();
  });

  test('paginates notifications without losing the unread total', () async {
    final client = MockClient((request) async {
      expect(request.url.queryParameters['limit'], '20');
      final cursor = request.url.queryParameters['cursor'];
      return json({
        'data': [
          {
            'id': cursor == null
                ? notificationId
                : '77777777-7777-4777-8777-777777777777',
            'type': 'WORK_ASSIGNED',
            'title': 'Trabalho atribuido',
            'workId': workId,
            'stageId': null,
            'createdAt': '2026-12-03T10:00:00Z',
            'readAt': null,
          },
        ],
        'page': {
          'limit': 20,
          'hasMore': cursor == null,
          'nextCursor': cursor == null ? '20' : null,
        },
        'unreadCount': 2,
      });
    });
    final api = Pi4ApiClient(
      baseUrl: 'http://127.0.0.1/api/v1',
      client: client,
    );
    final repository = ApiCollaborationRepository(api);

    final first = await repository.notifications('session-token');
    final second = await repository.notifications(
      'session-token',
      cursor: first.nextCursor,
    );
    final combined = first.append(second);

    expect(first.hasMore, isTrue);
    expect(combined.items, hasLength(2));
    expect(combined.hasMore, isFalse);
    expect(combined.unreadCount, 2);
    api.dispose();
    client.close();
  });

  test('reports a revoked bearer session explicitly', () async {
    final client = MockClient((_) async => http.Response('', 401));
    final repository = ApiCollaborationRepository(
      Pi4ApiClient(baseUrl: 'http://127.0.0.1/api/v1', client: client),
    );
    await expectLater(
      repository.notifications('revoked-token'),
      throwsA(CollaborationFailure.sessionExpired),
    );
    client.close();
  });
}
