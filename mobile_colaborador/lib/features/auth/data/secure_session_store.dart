import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'auth_api.dart';

class StoredSession {
  const StoredSession({required this.token, required this.expiresAt});

  final String token;
  final DateTime expiresAt;
}

abstract interface class SessionStore {
  Future<StoredSession?> read();
  Future<void> write(AuthSession session);
  Future<void> clear();
}

class SecureSessionStore implements SessionStore {
  SecureSessionStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const _tokenKey = 'pi4.mobile.session.token';
  static const _expiresAtKey = 'pi4.mobile.session.expiresAt';

  final FlutterSecureStorage _storage;

  @override
  Future<StoredSession?> read() async {
    final token = await _storage.read(key: _tokenKey);
    final expiresAtValue = await _storage.read(key: _expiresAtKey);
    if (token == null || expiresAtValue == null) {
      if (token != null || expiresAtValue != null) await clear();
      return null;
    }
    try {
      final expiresAt = DateTime.parse(expiresAtValue).toUtc();
      if (!RegExp(r'^m_[A-Za-z0-9_-]{43}$').hasMatch(token)) {
        await clear();
        return null;
      }
      return StoredSession(token: token, expiresAt: expiresAt);
    } on FormatException {
      await clear();
      return null;
    }
  }

  @override
  Future<void> write(AuthSession session) async {
    await _storage.write(
      key: _expiresAtKey,
      value: session.expiresAt.toUtc().toIso8601String(),
    );
    await _storage.write(key: _tokenKey, value: session.token);
  }

  @override
  Future<void> clear() async {
    await Future.wait([
      _storage.delete(key: _tokenKey),
      _storage.delete(key: _expiresAtKey),
    ]);
  }
}
