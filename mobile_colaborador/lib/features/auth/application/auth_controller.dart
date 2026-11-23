import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/auth_api.dart';
import '../data/secure_session_store.dart';

enum AuthStatus { restoring, unauthenticated, authenticated, unavailable }

class AuthController extends ChangeNotifier {
  AuthController({
    required this.gateway,
    required this.store,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final AuthGateway gateway;
  final SessionStore store;
  final DateTime Function() _clock;
  Timer? _expiryTimer;
  String? _token;

  AuthStatus status = AuthStatus.restoring;
  AuthIdentity? user;
  String? errorMessage;
  bool isBusy = false;

  Future<void> restore() async {
    status = AuthStatus.restoring;
    errorMessage = null;
    notifyListeners();

    StoredSession? stored;
    try {
      stored = await store.read();
    } on Exception {
      status = AuthStatus.unavailable;
      errorMessage = 'Não foi possível ler a sessão segura neste dispositivo.';
      notifyListeners();
      return;
    }

    if (stored == null) {
      _setUnauthenticated();
      return;
    }
    if (!_clock().toUtc().isBefore(stored.expiresAt)) {
      await _clearStoredSession();
      if (status == AuthStatus.unavailable) {
        notifyListeners();
        return;
      }
      errorMessage = 'A sessão expirou. Inicie sessão novamente.';
      _setUnauthenticated(notify: false);
      notifyListeners();
      return;
    }

    try {
      final identity = await gateway.currentSession(stored.token);
      _setAuthenticated(identity, stored.token, stored.expiresAt);
    } on AuthFailure catch (failure) {
      if (failure.kind == AuthFailureKind.expiredSession) {
        await _clearStoredSession();
        errorMessage = failure.message;
        _setUnauthenticated(notify: false);
      } else {
        status = AuthStatus.unavailable;
        errorMessage = failure.message;
      }
      notifyListeners();
    }
  }

  Future<void> login(String email, String password) async {
    if (isBusy) return;
    isBusy = true;
    errorMessage = null;
    notifyListeners();
    try {
      final session = await gateway.login(email.trim(), password);
      if (!_clock().toUtc().isBefore(session.expiresAt)) {
        throw const AuthFailure(
          AuthFailureKind.expiredSession,
          'A sessão recebida já expirou. Tente novamente.',
        );
      }
      try {
        await store.write(session);
      } on Exception {
        await _tryRevoke(session.token);
        throw const AuthFailure(
          AuthFailureKind.unavailable,
          'Não foi possível guardar a sessão segura neste dispositivo.',
        );
      }
      _setAuthenticated(session.user, session.token, session.expiresAt);
    } on AuthFailure catch (failure) {
      status = AuthStatus.unauthenticated;
      errorMessage = failure.message;
    } on Exception {
      status = AuthStatus.unauthenticated;
      errorMessage = 'Não foi possível concluir o início de sessão.';
    } finally {
      isBusy = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    if (isBusy) return;
    isBusy = true;
    notifyListeners();
    var revokeFailed = false;
    final token = _token;
    if (token != null) {
      try {
        await gateway.logout(token);
      } on Exception {
        revokeFailed = true;
      }
    }
    var storageFailed = false;
    try {
      await store.clear();
    } on Exception {
      storageFailed = true;
    }
    _clearIdentity();
    status = AuthStatus.unauthenticated;
    if (storageFailed) {
      errorMessage = 'Não foi possível limpar a sessão segura do dispositivo.';
    } else if (revokeFailed) {
      errorMessage = 'Sessão removida deste dispositivo; a revogação no servidor não foi confirmada.';
    } else {
      errorMessage = null;
    }
    isBusy = false;
    notifyListeners();
  }

  void clearError() {
    if (errorMessage == null) return;
    errorMessage = null;
    notifyListeners();
  }

  void _setAuthenticated(
    AuthIdentity identity,
    String token,
    DateTime expiresAt,
  ) {
    _expiryTimer?.cancel();
    user = identity;
    _token = token;
    status = AuthStatus.authenticated;
    errorMessage = null;
    final remaining = expiresAt.difference(_clock().toUtc());
    _expiryTimer = Timer(
      remaining.isNegative ? Duration.zero : remaining,
      () => unawaited(_expire()),
    );
    notifyListeners();
  }

  Future<void> _expire() async {
    _clearIdentity();
    status = AuthStatus.unauthenticated;
    errorMessage = 'A sessão expirou. Inicie sessão novamente.';
    try {
      await store.clear();
    } on Exception {
      errorMessage = 'A sessão expirou, mas não foi possível limpar o armazenamento seguro.';
    }
    notifyListeners();
  }

  void _setUnauthenticated({bool notify = true}) {
    _clearIdentity();
    status = AuthStatus.unauthenticated;
    if (notify) notifyListeners();
  }

  void _clearIdentity() {
    _expiryTimer?.cancel();
    _expiryTimer = null;
    _token = null;
    user = null;
  }

  Future<void> _clearStoredSession() async {
    try {
      await store.clear();
    } on Exception {
      status = AuthStatus.unavailable;
      errorMessage = 'Não foi possível limpar a sessão segura do dispositivo.';
    }
  }

  Future<void> _tryRevoke(String token) async {
    try {
      await gateway.logout(token);
    } on Exception {
      // The token still expires absolutely on the server after 30 minutes.
    }
  }

  @override
  void dispose() {
    _expiryTimer?.cancel();
    super.dispose();
  }
}
