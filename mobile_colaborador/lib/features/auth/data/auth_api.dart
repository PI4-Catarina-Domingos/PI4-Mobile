import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

enum AuthFailureKind {
  invalidCredentials,
  expiredSession,
  unavailable,
  unexpected,
}

class AuthFailure implements Exception {
  const AuthFailure(this.kind, this.message);

  final AuthFailureKind kind;
  final String message;

  @override
  String toString() => message;
}

class AuthIdentity {
  const AuthIdentity({
    required this.id,
    required this.displayName,
    required this.role,
    required this.clinicId,
    required this.canCreateOrders,
    required this.canCreateWorks,
  });

  final String id;
  final String displayName;
  final String role;
  final String? clinicId;
  final bool canCreateOrders;
  final bool canCreateWorks;

  factory AuthIdentity.fromJson(Map<String, dynamic> json) {
    final role = json['role'];
    final clinicId = json['clinicId'];
    final permissions = json['permissions'];
    if (json['id'] is! String ||
        json['displayName'] is! String ||
        !const {'ADMIN', 'COLLABORATOR', 'CLINIC'}.contains(role) ||
        (clinicId != null && clinicId is! String) ||
        permissions is! Map<String, dynamic> ||
        permissions['canCreateOrders'] is! bool ||
        permissions['canCreateWorks'] is! bool) {
      throw const FormatException('Invalid identity response');
    }

    return AuthIdentity(
      id: json['id'] as String,
      displayName: json['displayName'] as String,
      role: role as String,
      clinicId: clinicId as String?,
      canCreateOrders: permissions['canCreateOrders'] as bool,
      canCreateWorks: permissions['canCreateWorks'] as bool,
    );
  }
}

class AuthSession {
  const AuthSession({
    required this.token,
    required this.user,
    required this.expiresAt,
  });

  final String token;
  final AuthIdentity user;
  final DateTime expiresAt;
}

abstract interface class AuthGateway {
  Future<AuthSession> login(String email, String password);
  Future<AuthIdentity> currentSession(String token);
  Future<void> logout(String token);
}

class AuthApi implements AuthGateway {
  AuthApi({
    required this.client,
    required this.baseUri,
    this.timeout = const Duration(seconds: 8),
  });

  final http.Client client;
  final Uri baseUri;
  final Duration timeout;

  Uri get _loginUri => baseUri.resolve('/api/v1/auth/mobile/login');
  Uri get _sessionUri => baseUri.resolve('/api/v1/auth/mobile/session');
  Uri get _logoutUri => baseUri.resolve('/api/v1/auth/mobile/logout');

  @override
  Future<AuthSession> login(String email, String password) async {
    final response = await _send(
      client.post(
        _loginUri,
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email, 'password': password}),
      ),
    );
    if (response.statusCode == 401) {
      throw const AuthFailure(
        AuthFailureKind.invalidCredentials,
        'Email ou palavra-passe inválidos.',
      );
    }
    if (response.statusCode != 200) {
      throw _responseFailure(response.statusCode);
    }

    try {
      final data = _data(response);
      final token = data['token'];
      final user = data['user'];
      final expiresAt = data['expiresAt'];
      if (token is! String ||
          !RegExp(r'^m_[A-Za-z0-9_-]{43}$').hasMatch(token) ||
          user is! Map<String, dynamic> ||
          expiresAt is! String) {
        throw const FormatException('Invalid login response');
      }
      return AuthSession(
        token: token,
        user: AuthIdentity.fromJson(user),
        expiresAt: DateTime.parse(expiresAt).toUtc(),
      );
    } on FormatException {
      throw const AuthFailure(
        AuthFailureKind.unexpected,
        'A resposta da API não tem o formato esperado.',
      );
    }
  }

  @override
  Future<AuthIdentity> currentSession(String token) async {
    final response = await _send(
      client.get(_sessionUri, headers: _bearerHeaders(token)),
    );
    if (response.statusCode == 401) {
      throw const AuthFailure(
        AuthFailureKind.expiredSession,
        'A sessão expirou. Inicie sessão novamente.',
      );
    }
    if (response.statusCode != 200) {
      throw _responseFailure(response.statusCode);
    }

    try {
      final user = _data(response)['user'];
      if (user is! Map<String, dynamic>) {
        throw const FormatException('Invalid session response');
      }
      return AuthIdentity.fromJson(user);
    } on FormatException {
      throw const AuthFailure(
        AuthFailureKind.unexpected,
        'A resposta da API não tem o formato esperado.',
      );
    }
  }

  @override
  Future<void> logout(String token) async {
    final response = await _send(
      client.post(_logoutUri, headers: _bearerHeaders(token), body: '{}'),
    );
    if (response.statusCode == 204 || response.statusCode == 401) return;
    throw _responseFailure(response.statusCode);
  }

  Map<String, String> _bearerHeaders(String token) => {
    'Authorization': 'Bearer $token',
    'Content-Type': 'application/json',
  };

  Future<http.Response> _send(Future<http.Response> request) async {
    try {
      return await request.timeout(timeout);
    } on TimeoutException {
      throw const AuthFailure(
        AuthFailureKind.unavailable,
        'A API demorou demasiado tempo a responder.',
      );
    } on http.ClientException {
      throw const AuthFailure(
        AuthFailureKind.unavailable,
        'Não foi possível contactar a API.',
      );
    }
  }

  AuthFailure _responseFailure(int statusCode) {
    if (statusCode >= 500) {
      return const AuthFailure(
        AuthFailureKind.unavailable,
        'A API está temporariamente indisponível.',
      );
    }
    return const AuthFailure(
      AuthFailureKind.unexpected,
      'Não foi possível concluir o pedido de autenticação.',
    );
  }

  Map<String, dynamic> _data(http.Response response) {
    final body = jsonDecode(response.body);
    if (body is! Map<String, dynamic> ||
        body['data'] is! Map<String, dynamic>) {
      throw const FormatException('Invalid API response');
    }
    return body['data'] as Map<String, dynamic>;
  }
}
