import 'package:mobile_colaborador/features/auth/data/auth_api.dart';
import 'package:mobile_colaborador/features/auth/data/secure_session_store.dart';

class FakeAuthGateway implements AuthGateway {
  FakeAuthGateway({this.role = 'COLLABORATOR', this.failure, this.expiresAt});

  final String role;
  final AuthFailure? failure;
  final DateTime? expiresAt;
  int sessionCalls = 0;
  int logoutCalls = 0;
  String? lastToken;

  AuthIdentity get identity => AuthIdentity(
    id: '00000000-0000-4000-8000-000000000001',
    displayName: 'Conta de demonstração',
    role: role,
    clinicId: role == 'CLINIC' ? '00000000-0000-4000-8000-000000000002' : null,
    canCreateOrders: false,
    canCreateWorks: false,
  );

  @override
  Future<AuthSession> login(String email, String password) async {
    if (failure != null) throw failure!;
    lastToken = 'm_${'a' * 43}';
    return AuthSession(
      token: lastToken!,
      user: identity,
      expiresAt:
          expiresAt ?? DateTime.now().toUtc().add(const Duration(minutes: 30)),
    );
  }

  @override
  Future<AuthIdentity> currentSession(String token) async {
    sessionCalls++;
    lastToken = token;
    if (failure != null) throw failure!;
    return identity;
  }

  @override
  Future<void> logout(String token) async {
    logoutCalls++;
    lastToken = token;
  }
}

class MemorySessionStore implements SessionStore {
  StoredSession? value;
  int clearCalls = 0;

  @override
  Future<StoredSession?> read() async => value;

  @override
  Future<void> write(AuthSession session) async {
    value = StoredSession(token: session.token, expiresAt: session.expiresAt);
  }

  @override
  Future<void> clear() async {
    clearCalls++;
    value = null;
  }
}
