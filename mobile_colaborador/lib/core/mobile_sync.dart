import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

import '../features/auth/api_auth_repository.dart';
import '../features/auth/auth_session.dart';
import 'api_client.dart';
import 'mobile_store.dart';

enum LinkState { connecting, online, offline, stale }

class SyncScope extends InheritedNotifier<MobileSync> {
  const SyncScope({super.key, required super.child, required MobileSync sync})
    : super(notifier: sync);
  static MobileSync? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SyncScope>()?.notifier;
}

/// The manifest is replaced only after every page belongs to the same snapshot.
class Snapshot {
  Snapshot(this.pages, this.state);
  final List<Json> pages;
  final Json state;
  List<Json> get rows => [
    for (final p in pages) ...(p['rows'] as List).cast<Json>(),
  ];

  static Snapshot saved(Map<String, Json> records) => Snapshot([
    for (int i = 0; records.containsKey('$i'); i++) records['$i']!,
  ], records['state'] ?? {});

  // Keep the offline schema independent from future extensions to the API.
  // Never save free text, clinical detail or entire nested JSON objects.
  static Json _project(Json row, {required bool clinic}) {
    final id = row['id'];
    final status = row['status'];
    const orders = {
      'Novo',
      'Por aceitar',
      'Aceite',
      'Em processamento',
      'Concluído',
    };
    const executions = {'AVAILABLE', 'IN_PROGRESS', 'PAUSED', 'COMPLETED'};
    if (id is! String ||
        id.isEmpty ||
        !(clinic ? orders : executions).contains(status)) {
      throw const FormatException();
    }
    return {
      'id': id,
      'status': status,
      if (clinic) ...{
        if (row['createdAt'] != null)
          'createdAt': DateTime.parse(row['createdAt'])
              .toUtc()
              .toIso8601String(),
        if (row['workCount'] is int) 'workCount': row['workCount'],
      } else ...{
        if (row['revision'] is int) 'revision': row['revision'],
        if (row['mine'] is bool) 'mine': row['mine'],
        if (row['executionId'] is String &&
            Uuid.isValidUUID(fromString: row['executionId']))
          'executionId': row['executionId'],
      },
    };
  }

  Future<Snapshot> update(
    Future<Json> Function(Json) fetch, {
    required bool clinic,
  }) async {
    final collected = <Json>[];
    final seen = <String>{};
    int offset = 0;
    String? cursor;
    while (true) {
      final old = collected.length < pages.length
          ? pages[collected.length]
          : null;
      final data = await fetch({
        'offset': offset,
        'known': old?['versions'] ?? {},
        if (offset == 0) 'since': state['cursor'] else 'snapshot': cursor,
      });
      final received = data['cursor'] as String;
      final at = DateTime.parse(data['serverAt']).toUtc().toIso8601String();
      if (cursor != null && received != cursor) throw const FormatException();
      cursor = received;
      if (data['unchanged'] == true &&
          offset == 0 &&
          received == state['cursor']) {
        return Snapshot(pages, {...state, 'at': at});
      }
      final ids = (data['ids'] as List).cast<String>();
      final versions = data['versions'] as Json;
      final known = old?['versions'] as Json? ?? {};
      final values = <String, Json>{
        for (final v in (old?['rows'] as List? ?? []).cast<Json>())
          if (known[v['id']] == versions[v['id']]) v['id']: v,
      };
      final updates = <String>{};
      for (final changed in (data['changes'] as List).cast<Json>()) {
        final id = changed['id'];
        if (id is! String || !ids.contains(id) || !updates.add(id)) {
          throw const FormatException();
        }
        values[id] = changed;
      }
      if (ids.length != versions.length) throw const FormatException();
      for (final id in ids) {
        if (!seen.add(id) ||
            !values.containsKey(id) ||
            versions[id] is! String) {
          throw const FormatException();
        }
      }
      collected.add({
        'versions': versions,
        'rows': [for (final id in ids) _project(values[id]!, clinic: clinic)],
      });
      final next = data['next'] as int?;
      if (next == null) {
        final result = Snapshot(collected, {'cursor': cursor, 'at': at});
        if (clinic && state['cursor'] != null) {
          final previous = {for (final row in rows) row['id']: row['status']};
          final alerts = <String, dynamic>{...?state['alerts'] as Json?}
            ..removeWhere((id, _) => !seen.contains(id));
          for (final row in result.rows) {
            if (previous[row['id']] != row['status']) {
              alerts[row['id']] = row['status'];
            }
          }
          result.state['alerts'] = alerts;
        }
        return result;
      }
      if (next <= offset || next != offset + ids.length) {
        throw const FormatException();
      }
      offset = next;
    }
  }
}

class MobileSync extends ChangeNotifier
    with WidgetsBindingObserver
    implements OperationJournal {
  MobileSync(
    this.auth,
    this.session,
    this.store,
    this.expire,
    this.updateIdentity,
  );
  final ApiAuthRepository auth;
  final AuthSession session;
  final MobileStore store;
  final VoidCallback expire;
  final ValueChanged<AuthIdentity> updateIdentity;
  bool _closed = false, busy = false;
  bool fast = false;
  Timer? _timer;
  LinkState link = LinkState.connecting;
  Snapshot snapshot = Snapshot([], {});
  Map<String, Json> operations = {};
  int completed = 0;
  bool get clinic => session.user.role == AccountRole.clinic;
  String get _token => session.token!;
  List<Json> get rows => snapshot.rows;
  DateTime? get last =>
      DateTime.tryParse(snapshot.state['at'] ?? '')?.toLocal();
  bool get online => link == LinkState.online && !_closed;
  Duration get period => Duration(minutes: fast ? 1 : 2);
  void _emit() {
    if (!_closed) notifyListeners();
  }

  Future<void> start() async {
    snapshot = Snapshot.saved(await store.read('snapshot'));
    fast = snapshot.state['fast'] == true;
    operations = await store.read('operations');
    if (_closed) return;
    auth.apiClient.journal = this;
    WidgetsBinding.instance.addObserver(this);
    _schedule();
    unawaited(refresh());
  }

  void _schedule() {
    _timer?.cancel();
    if (!_closed) _timer = Timer.periodic(period, (_) => refresh());
  }

  void cadence(bool value) {
    fast = value;
    _schedule();
    _emit();
    unawaited(refresh());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _timer?.cancel();
    if (state == AppLifecycleState.resumed && !_closed) {
      if (!session.expiresAt!.isAfter(DateTime.now())) {
        expire();
        return;
      }
      _schedule();
      unawaited(refresh());
    }
  }

  Future<dynamic> _request(String path, [Json? body]) async {
    final r = await auth.apiClient.send(
      body == null ? 'GET' : 'POST',
      path,
      token: _token,
      data: body,
    );
    if (r.statusCode == 401) {
      throw const AuthException('Sessão expirada', code: 'UNAUTHENTICATED');
    }
    if (r.statusCode == 409) {
      throw const ApiTransportError('RESTART', 'Atualização concorrente.');
    }
    if (r.statusCode != 200) throw const FormatException();
    return jsonDecode(utf8.decode(r.bodyBytes))['data'];
  }

  Future<void> refresh() async {
    if (_closed || busy) return;
    busy = true;
    _emit();
    try {
      final user = await auth.refreshSession(session);
      if (_closed) return;
      if (user.id != session.user.id ||
          user.role != session.user.role ||
          user.clinicId != session.user.clinicId) {
        expire();
        return;
      }
      updateIdentity(user);
      Future<Snapshot> pull() => snapshot.update(
        (json) async => (await _request('mobile/sync', json)) as Json,
        clinic: clinic,
      );
      Snapshot result;
      try {
        result = await pull();
      } on ApiTransportError catch (e) {
        if (e.code != 'RESTART') rethrow;
        result = await pull();
      }
      if (_closed) return;
      result.state['fast'] = fast;
      await store.replaceSnapshot(result.state, result.pages);
      if (_closed) return;
      snapshot = result;
      link = LinkState.online;
      completed++;
      for (final entry in operations.entries.toList()) {
        if (_closed) return;
        if (entry.value['status'] != 'Pendente' ||
            _sending.contains(entry.key)) {
          continue;
        }
        final receipt = await _request('mobile/receipts/${entry.key}') as Json?;
        if (receipt != null) {
          final same =
              entry.value['work'] == receipt['workId'] &&
              entry.value['action'] == receipt['action'];
          await _record(
            entry.key,
            entry.value,
            same ? 'Sincronizada' : 'Conflito',
          );
        } else if (entry.value['revision'] != null) {
          final current = rows
              .where((row) => row['id'] == entry.value['work'])
              .firstOrNull;
          if (current == null ||
              current['revision'] != entry.value['revision'] ||
              (entry.value['execution'] != null &&
                  entry.value['execution'] != current['executionId'])) {
            await _record(entry.key, entry.value, 'Conflito');
          }
        }
      }
    } on AuthException catch (e) {
      if (e.code == 'UNAUTHENTICATED' || e.code == 'FORBIDDEN') {
        if (!_closed) expire();
      } else {
        link = const {'NETWORK_ERROR', 'REQUEST_TIMEOUT'}.contains(e.code)
            ? LinkState.offline
            : LinkState.stale;
      }
    } on ApiTransportError catch (e) {
      link = e.code == 'RESTART' ? LinkState.stale : LinkState.offline;
    } on Object {
      link = LinkState.stale;
    } finally {
      busy = false;
      _emit();
    }
  }

  final _sending = <String>{};
  Future<void> _record(String key, Json item, String status) async {
    if (_closed) return;
    final value = {...item, 'status': status};
    await store.operation(key, value);
    operations[key] = value;
    _emit();
  }

  @override
  Future<http.Response> track(
    String token,
    String work,
    String action,
    int? revision,
    Future<http.Response> Function(String) submit,
  ) async {
    if (token != _token ||
        _closed ||
        !online ||
        !session.expiresAt!.isAfter(DateTime.now())) {
      throw const ApiTransportError(
        'OFFLINE',
        'Atualize a ligação antes de continuar.',
      );
    }
    final key = const Uuid().v4();
    final item = {
      'work': work,
      'action': action,
      'revision': revision,
      'execution': rows
          .where((e) => e['id'] == work)
          .firstOrNull?['executionId'],
      'at': DateTime.now().toUtc().toIso8601String(),
    };
    _sending.add(key);
    try {
      await _record(key, item, 'Pendente');
      if (_closed) {
        throw const ApiTransportError('SESSION', 'Sessão terminada.');
      }
      final response = await submit(key);
      final code = response.statusCode;
      await _record(
        key,
        item,
        code >= 200 && code < 300
            ? 'Sincronizada'
            : code == 409
            ? 'Conflito'
            : code >= 500
            ? 'Pendente'
            : 'Rejeitada',
      );
      if (code == 401 && !_closed) expire();
      return response;
    } on TimeoutException {
      link = LinkState.offline;
      rethrow;
    } on http.ClientException {
      link = LinkState.offline;
      rethrow;
    } on Object {
      link = LinkState.stale;
      throw const ApiTransportError(
        'JOURNAL',
        'Não foi possível confirmar a operação.',
      );
    } finally {
      _sending.remove(key);
      _emit();
      if (online) unawaited(refresh());
    }
  }

  @override
  void dispose() {
    _closed = true;
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    if (identical(auth.apiClient.journal, this)) auth.apiClient.journal = null;
    super.dispose();
  }
}
