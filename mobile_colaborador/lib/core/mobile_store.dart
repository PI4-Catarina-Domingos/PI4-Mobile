import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../features/auth/auth_session.dart';

typedef Json = Map<String, dynamic>;

/// A new login gets a new encryption key and namespace, even on the same phone.
/// The vault and Keystore are also separated by Android application ID.
class MobileVault {
  MobileVault(this.origin, this.role);
  final String origin;
  final AccountRole role;
  final _secure = const FlutterSecureStorage();
  String get _slot => 'pi4.session.v1.${role.name}';

  Future<Json?> read() async {
    final raw = await _secure.read(key: _slot);
    if (raw == null) return null;
    final value = jsonDecode(raw) as Json;
    if (value['origin'] != origin ||
        value['role'] != role.name ||
        !DateTime.parse(value['expires']).isAfter(DateTime.now())) {
      await erase(discardScope: value['scope']);
      return null;
    }
    return value;
  }

  Future<Json> save(AuthSession session) async {
    final key = await AesGcm.with256bits().newSecretKey();
    final value = <String, dynamic>{
      'origin': origin,
      'role': role.name,
      'user': session.user.id,
      'clinic': session.user.clinicId,
      'token': session.token!,
      'expires': session.expiresAt!.toUtc().toIso8601String(),
      'scope': const Uuid().v4(),
      'key': base64Encode(await key.extractBytes()),
    };
    await _secure.write(key: _slot, value: jsonEncode(value));
    return value;
  }

  Future<void> erase({String? discardScope}) async {
    await _secure.delete(key: _slot);
    if (discardScope != null && Uuid.isValidUUID(fromString: discardScope)) {
      await deleteDatabase(
        path.join(await getDatabasesPath(), 'pi4_$discardScope.db'),
      );
    }
  }
}

/// No credentials, documents, patient names or free text in this database.
/// AAD binds each encrypted record to its session, collection and slot.
class MobileStore {
  MobileStore._(this.db, this._key, this.scope);
  final Database db;
  final SecretKey _key;
  final String scope;
  final _cipher = AesGcm.with256bits();
  static const version = 2;

  static Future<void> migrate(Database db, int from, int to) async {
    if (from < 1 && to >= 1) {
      await db.execute(
        'CREATE TABLE snapshot (slot TEXT PRIMARY KEY, payload BLOB NOT NULL)',
      );
    }
    if (from < 2 && to >= 2) {
      await db.execute(
        'CREATE TABLE operations (slot TEXT PRIMARY KEY, payload BLOB NOT NULL)',
      );
    }
  }

  static Future<MobileStore> open(Json identity) async {
    final scope = identity['scope'] as String;
    if (!Uuid.isValidUUID(fromString: scope)) throw const FormatException();
    final bytes = base64Decode(identity['key']);
    if (bytes.length != 32) throw const FormatException();
    final database = await openDatabase(
      path.join(await getDatabasesPath(), 'pi4_$scope.db'),
      version: version,
      onCreate: (db, v) => migrate(db, 0, v),
      onUpgrade: migrate,
    );
    return MobileStore._(database, SecretKey(bytes), scope);
  }

  Future<Uint8List> _seal(String table, String slot, Json value) async {
    final result = await _cipher.encrypt(
      utf8.encode(jsonEncode(value)),
      secretKey: _key,
      aad: utf8.encode('$scope/$table/$slot'),
    );
    return Uint8List.fromList(result.concatenation());
  }

  Future<Map<String, Json>> read(String table) async {
    final rows = await db.query(table, orderBy: 'rowid DESC');
    final out = <String, Json>{};
    for (final row in rows) {
      final slot = row['slot'] as String;
      final box = SecretBox.fromConcatenation(
        row['payload'] as Uint8List,
        nonceLength: 12,
        macLength: 16,
      );
      final raw = await _cipher.decrypt(
        box,
        secretKey: _key,
        aad: utf8.encode('$scope/$table/$slot'),
      );
      out[slot] = jsonDecode(utf8.decode(raw)) as Json;
    }
    return out;
  }

  Future<void> replaceSnapshot(Json state, List<Json> pages) async {
    final records = <String, Json>{
      'state': state,
      for (int i = 0; i < pages.length; i++) '$i': pages[i],
    };
    final rows = await Future.wait(
      records.entries.map(
        (e) async => {
          'slot': e.key,
          'payload': await _seal('snapshot', e.key, e.value),
        },
      ),
    );
    await db.transaction((tx) async {
      final batch = tx.batch()..delete('snapshot');
      for (final row in rows) {
        batch.insert('snapshot', row);
      }
      await batch.commit(noResult: true);
    });
  }

  Future<void> operation(String key, Json value) async {
    final data = await _seal('operations', key, value);
    await db.transaction((tx) async {
      await tx.insert('operations', {
        'slot': key,
        'payload': data,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }

  Future<void> destroy() async {
    final file = db.path;
    await db.close();
    await deleteDatabase(file);
  }
}
