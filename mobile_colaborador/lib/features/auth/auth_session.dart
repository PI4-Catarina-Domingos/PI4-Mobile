enum AccountRole {
  administrator('Administrador'),
  collaborator('Colaborador'),
  clinic('Clínica');

  const AccountRole(this.label);

  final String label;

  static AccountRole parse(String value) => switch (value) {
    'ADMIN' => AccountRole.administrator,
    'COLLABORATOR' => AccountRole.collaborator,
    'CLINIC' => AccountRole.clinic,
    _ => throw const AuthException(
      'A API devolveu um perfil de utilizador desconhecido.',
      code: 'INVALID_API_RESPONSE',
    ),
  };
}

class AuthIdentity {
  const AuthIdentity({
    required this.id,
    this.email = '',
    required this.displayName,
    required this.role,
    required this.clinicId,
    required this.canCreateOrders,
    required this.canCreateWorks,
  });

  final String id;
  final String email;
  final String displayName;
  final AccountRole role;
  final String? clinicId;
  final bool canCreateOrders;
  final bool canCreateWorks;

  factory AuthIdentity.fromJson(Object? value) {
    if (value is! Map) {
      throw const AuthException(
        'A API devolveu uma identidade incompleta.',
        code: 'INVALID_API_RESPONSE',
      );
    }
    final user = value.map((key, value) => MapEntry(key.toString(), value));
    final permissionsValue = user['permissions'];
    if (permissionsValue is! Map) {
      throw const AuthException(
        'A API devolveu permissões num formato inválido.',
        code: 'INVALID_API_RESPONSE',
      );
    }
    final permissions = permissionsValue.map(
      (key, value) => MapEntry(key.toString(), value),
    );
    final id = user['id'];
    final email = user['email'];
    final displayName = user['displayName'];
    final role = user['role'];
    final clinicId = user['clinicId'];
    final canCreateOrders = permissions['canCreateOrders'];
    final canCreateWorks = permissions['canCreateWorks'];

    if (id is! String ||
        id.isEmpty ||
        email is! String ||
        !email.contains('@') ||
        displayName is! String ||
        displayName.trim().isEmpty ||
        role is! String ||
        (clinicId != null && clinicId is! String) ||
        canCreateOrders is! bool ||
        canCreateWorks is! bool) {
      throw const AuthException(
        'A API devolveu uma identidade incompleta.',
        code: 'INVALID_API_RESPONSE',
      );
    }

    return AuthIdentity(
      id: id,
      email: email,
      displayName: displayName.trim(),
      role: AccountRole.parse(role),
      clinicId: clinicId as String?,
      canCreateOrders: canCreateOrders,
      canCreateWorks: canCreateWorks,
    );
  }

  String get initials {
    final parts = displayName
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2);
    final value = parts.map((part) => part[0].toUpperCase()).join();
    return value.isEmpty ? 'PI' : value;
  }

  @override
  bool operator ==(Object other) =>
      other is AuthIdentity &&
      other.id == id &&
      other.email == email &&
      other.displayName == displayName &&
      other.role == role &&
      other.clinicId == clinicId &&
      other.canCreateOrders == canCreateOrders &&
      other.canCreateWorks == canCreateWorks;

  @override
  int get hashCode => Object.hash(
    id,
    email,
    displayName,
    role,
    clinicId,
    canCreateOrders,
    canCreateWorks,
  );
}

class AuthSession {
  const AuthSession({
    required this.user,
    required this.token,
    required this.expiresAt,
    required this.isDemo,
  });

  final AuthIdentity user;
  final String? token;
  final DateTime? expiresAt;
  final bool isDemo;

  AuthSession copyWithUser(AuthIdentity nextUser) => AuthSession(
    user: nextUser,
    token: token,
    expiresAt: expiresAt,
    isDemo: isDemo,
  );
}

class AuthException implements Exception {
  const AuthException(this.message, {this.code});

  final String message;
  final String? code;

  @override
  String toString() => message;
}

abstract interface class AuthRepository {
  bool get isDemo;

  Future<AuthSession> login(String email, String password);

  Future<AuthIdentity> refreshSession(AuthSession session);

  Future<void> logout(AuthSession session);

  void dispose();
}

class UnavailableAuthRepository implements AuthRepository {
  const UnavailableAuthRepository(this._error);

  final AuthException _error;

  @override
  bool get isDemo => false;

  @override
  Future<AuthSession> login(String email, String password) async =>
      throw _error;

  @override
  Future<AuthIdentity> refreshSession(AuthSession session) async =>
      throw _error;

  @override
  Future<void> logout(AuthSession session) async {}

  @override
  void dispose() {}
}

class DemoAuthRepository implements AuthRepository {
  static const demoIdentity = AuthIdentity(
    id: 'demo-collaborator',
    displayName: 'Ana Martins',
    role: AccountRole.collaborator,
    clinicId: null,
    canCreateOrders: false,
    canCreateWorks: false,
  );

  @override
  bool get isDemo => true;

  @override
  Future<AuthSession> login(String email, String password) async {
    if (!email.contains('@') || password.isEmpty) {
      throw const AuthException(
        'Introduza um email válido e a palavra-passe de demonstração.',
        code: 'INVALID_CREDENTIALS',
      );
    }
    return const AuthSession(
      user: demoIdentity,
      token: null,
      expiresAt: null,
      isDemo: true,
    );
  }

  @override
  Future<AuthIdentity> refreshSession(AuthSession session) async =>
      session.user;

  @override
  Future<void> logout(AuthSession session) async {}

  @override
  void dispose() {}
}
