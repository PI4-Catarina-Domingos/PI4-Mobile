import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/api_client.dart';
import 'auth_session.dart';

class ApiAuthRepository implements AuthRepository {
  ApiAuthRepository({
    required String baseUrl,
    http.Client? client,
    Duration requestTimeout = const Duration(seconds: 15),
  }) : apiClient = Pi4ApiClient(
         baseUrl: baseUrl,
         client: client,
         requestTimeout: requestTimeout,
       );

  final Pi4ApiClient apiClient;

  @override
  bool get isDemo => false;

  Future<http.Response> _send(Future<http.Response> request) async {
    try {
      return await request;
    } on ApiTransportError catch (error) {
      throw AuthException(error.message, code: error.code);
    }
  }

  @override
  Future<AuthSession> login(String email, String password) async {
    final response = await _send(
      apiClient.send(
        'POST',
        'auth/mobile/login',
        data: {'email': email, 'password': password},
      ),
    );
    if (response.statusCode != 200) throw _responseError(response);

    try {
      final data = _map(_map(jsonDecode(response.body))['data']);
      final expiresAt = DateTime.tryParse(data['expiresAt'] as String? ?? '');
      final token = data['token'];
      if (token is! String || token.isEmpty || expiresAt == null) {
        throw const AuthException(
          'A resposta de login da API está incompleta.',
          code: 'INVALID_API_RESPONSE',
        );
      }
      return AuthSession(
        user: AuthIdentity.fromJson(data['user']),
        token: token,
        expiresAt: expiresAt,
        isDemo: false,
      );
    } on AuthException {
      rethrow;
    } on Object {
      throw const AuthException(
        'A resposta de login da API não tem o formato esperado.',
        code: 'INVALID_API_RESPONSE',
      );
    }
  }

  @override
  Future<AuthIdentity> refreshSession(AuthSession session) async {
    final token = session.token;
    if (session.isDemo || token == null || token.isEmpty) {
      throw const AuthException(
        'Não existe uma sessão API para atualizar.',
        code: 'UNAUTHENTICATED',
      );
    }

    return validateToken(token);
  }

  Future<AuthIdentity> validateToken(String token) async {
    final response = await _send(
      apiClient.send('GET', 'auth/mobile/session', token: token),
    );
    if (response.statusCode != 200) throw _responseError(response);

    try {
      final data = _map(_map(jsonDecode(response.body))['data']);
      return AuthIdentity.fromJson(data['user']);
    } on AuthException {
      rethrow;
    } on Object {
      throw const AuthException(
        'A resposta de sessão da API não tem o formato esperado.',
        code: 'INVALID_API_RESPONSE',
      );
    }
  }

  @override
  Future<void> logout(AuthSession session) async {
    final token = session.token;
    if (session.isDemo || token == null || token.isEmpty) return;

    final response = await _send(
      apiClient.send('POST', 'auth/mobile/logout', token: token),
    );
    if (response.statusCode != 204) throw _responseError(response);
  }

  AuthException _responseError(http.Response response) {
    String? code;
    try {
      final error = _map(_map(jsonDecode(response.body))['error']);
      code = error['code'] as String?;
    } on Object {
      code = null;
    }

    if (response.statusCode == 401 && code == 'INVALID_CREDENTIALS') {
      return AuthException('Email ou palavra-passe incorretos.', code: code);
    }
    if (response.statusCode == 401) {
      return const AuthException(
        'A sessão expirou ou foi revogada. Inicie sessão novamente.',
        code: 'UNAUTHENTICATED',
      );
    }
    if (response.statusCode == 403) {
      return AuthException(
        'Esta conta não tem acesso à aplicação.',
        code: code ?? 'FORBIDDEN',
      );
    }
    if (response.statusCode == 422) {
      return AuthException(
        'Os dados enviados não são válidos.',
        code: code ?? 'VALIDATION_ERROR',
      );
    }
    return AuthException(
      'O serviço do laboratório respondeu com um erro (${response.statusCode}).',
      code: code,
    );
  }

  static Map<String, dynamic> _map(Object? value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) {
      return value.map((key, value) => MapEntry(key.toString(), value));
    }
    throw const FormatException('Objeto JSON inválido.');
  }

  @override
  void dispose() {
    apiClient.dispose();
  }
}
