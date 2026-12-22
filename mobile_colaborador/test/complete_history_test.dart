import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile_colaborador/core/api_client.dart';
import 'package:mobile_colaborador/features/production/production_repository.dart';

void main() {
  test(
    'complete history follows all cursors and removes overlapping event IDs',
    () async {
      final offsets = <int>[];
      final client = MockClient((request) async {
        final segment = request.url.pathSegments.last;
        Object data = [];
        final meta = <String, dynamic>{};
        if (segment == 'work') {
          data = {
            'id': 'work',
            'orderId': 'order',
            'typeName': 'Tipo',
            'revision': 150,
          };
        }
        if (segment == 'events') {
          final offset = int.parse(request.url.queryParameters['cursor']!);
          offsets.add(offset);
          data = [
            for (
              int i = offset == 0 ? 0 : 99;
              i < (offset == 0 ? 100 : 126);
              i++
            )
              {
                'id': '$i',
                'actorId': 'test',
                'operation': 'START',
                'occurredAt': '2026-12-22T10:00:00Z',
              },
          ];
          meta['page'] = {
            'hasMore': offset == 0,
            'nextCursor': offset == 0 ? '100' : null,
          };
        }
        return http.Response(jsonEncode({'data': data, ...meta}), 200);
      });
      final repo = ApiProductionRepository(
        Pi4ApiClient(baseUrl: 'https://example.test/api/v1', client: client),
      );
      final result = await repo.work('synthetic', 'work');
      expect(offsets, [0, 100]);
      expect(result.events, hasLength(126));
      expect(result.events.last.id, '125');
    },
  );
}
