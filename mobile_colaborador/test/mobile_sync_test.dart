import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_colaborador/core/mobile_sync.dart';

void main() {
  test('only authorized operational fields reach the offline cache', () async {
    for (final clinic in [true, false]) {
      final snapshot = await Snapshot([], {}).update(
        (_) async => {
          'cursor': 'v1',
          'serverAt': '2026-12-22T10:00:00Z',
          'ids': ['order'],
          'versions': {'order': 'r1'},
          'changes': [
            {
              'id': 'order',
              'status': clinic ? 'Novo' : 'AVAILABLE',
              'workCount': 3,
              'revision': 1,
              'patient': {'name': 'synthetic'},
              'notes': ['private'],
              'document': 'synthetic.pdf',
            },
          ],
        },
        clinic: clinic,
      );
      expect(snapshot.rows.single, {
        'id': 'order',
        'status': clinic ? 'Novo' : 'AVAILABLE',
        if (clinic) 'workCount': 3 else 'revision': 1,
      });
    }
  });

  test('a newer revision must not reuse unchanged cached data', () async {
    final previous = Snapshot(
      [
        {
          'versions': {'order': 'r1'},
          'rows': [
            {'id': 'order', 'status': 'Novo'},
          ],
        },
      ],
      {'cursor': 'v1'},
    );
    await expectLater(
      previous.update(
        (_) async => {
          'cursor': 'v2',
          'serverAt': '2026-12-22T10:00:00Z',
          'ids': ['order'],
          'versions': {'order': 'r2'},
          'changes': [],
        },
        clinic: true,
      ),
      throwsFormatException,
    );
    expect(previous.state['cursor'], 'v1');
  });

  test(
    'full snapshot, page replacement, incremental updates and deletion',
    () async {
      final original = Snapshot([], {});
      final stored = await original.update((request) async {
        final i = request['offset'] as int;
        return {
          'cursor': 'v1',
          'serverAt': '2026-12-22T10:00:00Z',
          'ids': ['$i'],
          'versions': {'$i': 'r1'},
          'changes': [
            {'id': '$i', 'status': 'Novo'},
          ],
          'next': i == 0 ? 1 : null,
        };
      }, clinic: true);
      expect(stored.rows.length, 2);
      final same = await stored.update((r) async {
        expect(r['since'], 'v1');
        return {
          'unchanged': true,
          'cursor': 'v1',
          'serverAt': '2026-12-22T10:02:00Z',
        };
      }, clinic: true);
      expect(same.rows, stored.rows);
      final next = await same.update((r) async {
        expect(r['known'], {'0': 'r1'});
        return {
          'cursor': 'v2',
          'serverAt': '2026-12-22T10:03:00Z',
          'ids': ['0'],
          'versions': {'0': 'r2'},
          'changes': [
            {'id': '0', 'status': 'Aceite'},
          ],
        };
      }, clinic: true);
      expect(next.rows.single['status'], 'Aceite');
      expect(next.state['alerts'], {'0': 'Aceite'});
      expect(stored.rows.length, 2);
    },
  );
  test(
    'incomplete and duplicate snapshots never overwrite a previous page',
    () async {
      for (final ids in [
        ['a', 'a'],
        ['a', 'b'],
      ]) {
        await expectLater(
          Snapshot([], {}).update(
            (_) async => {
              'cursor': 'v',
              'serverAt': '2026-12-22T10:00:00Z',
              'ids': ids,
              'versions': {'a': 'r'},
              'changes': [
                {'id': 'a'},
              ],
            },
            clinic: false,
          ),
          throwsFormatException,
        );
      }
    },
  );
}
