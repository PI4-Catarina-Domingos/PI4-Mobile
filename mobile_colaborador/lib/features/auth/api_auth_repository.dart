import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'auth_session.dart';

class ApiAuthRepository implements AuthRepository {
  ApiAuthRepository({
    required String baseUrl,
    http.Client? client,
    this._requestTimeout = const Duration(seconds: 15),
  }) : _baseUri = _parseBaseUrl(baseUrl),
       _client = client ?? http.Client(),
       _ownsClient = client == null;

  final Uri _baseUri;
  final http.Client _client;
  final bool _ownsClient;
  final Duration _requestTimeout;

  @override
  bool get isDemo => false;

  static Uri _parseBaseUrl(String value) {
    final uri = Uri.tryParse(value.trim());
    if (uri == null ||
        !uri.hasAuthority ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.query.isNotEmpty ||
        uri.fragment.isNotEmpty) {
      throw ArgumentError.value(value, 'baseUrl', 'URL de API inválido.');
    }

    const localDebugHosts = {'localhost', '127.0.0.1', '::1', '10.0.2.2'};
    if (!kDebugMode || !localDebugHosts.contains(uri.host)) {
      throw ArgumentError.value(
        value,
        'baseUrl',
        'A integração atual da API está limitada a hosts locais em debug.',
      );
    }
    if (uri.scheme != 'https' && uri.scheme != 'http') {
      throw ArgumentError.value(
        value,
        'baseUrl',
        'A API requer HTTPS; HTTP só é permitido para hosts locais em debug.',
      );
    }

    var path = uri.path;
    while (path.endsWith('/')) {
      path = path.substring(0, path.length - 1);
    }
    return uri.replace(path: '$path/');
  }

  Uri _endpoint(String path) => _baseUri.resolve(path);

  Future<http.Response> _send(Future<http.Response> request) async {
    try {
      return await request.timeout(_requestTimeout);
    } on TimeoutException {
      throw const AuthException(
        'A API demorou demasiado tempo a responder. Tente novamente.',
        code: 'REQUEST_TIMEOUT',
      );
    } on http.ClientException {
      throw const AuthException(
        'Não foi possível ligar à API PI4. Verifique a ligação e o endereço configurado.',
        code: 'NETWORK_ERROR',
      );
    }
  }

  @override
  Future<AuthSession> login(String email, String password) async {
    final response = await _send(
      _client.post(
        _endpoint('auth/mobile/login'),
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email, 'password': password}),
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

    final response = await _send(
      _client.get(
        _endpoint('auth/mobile/session'),
        headers: {'Authorization': 'Bearer $token'},
      ),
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
      _client.post(
        _endpoint('auth/mobile/logout'),
        headers: {'Authorization': 'Bearer $token'},
      ),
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
    if (response.statusCode == 401 && code == 'UNAUTHENTICATED') {
      return AuthException(
        'A sessão expirou ou foi revogada. Inicie sessão novamente.',
        code: code,
      );
    }
    if (response.statusCode == 403) {
      return AuthException(
        'Esta conta não tem acesso ao perfil de Colaborador.',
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
      'A API PI4 respondeu com um erro (${response.statusCode}).',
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
    if (_ownsClient) _client.close();
  }
}
