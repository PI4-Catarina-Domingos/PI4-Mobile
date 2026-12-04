import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class ApiTransportError implements Exception {
  const ApiTransportError(this.code, this.message);

  final String code;
  final String message;
}

class Pi4ApiClient {
  Pi4ApiClient({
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

  static Uri _parseBaseUrl(String value) {
    final uri = Uri.tryParse(value.trim());
    const localHosts = {'localhost', '127.0.0.1', '::1', '10.0.2.2'};
    if (uri == null ||
        !uri.hasAuthority ||
        !localHosts.contains(uri.host) ||
        !kDebugMode ||
        !{'http', 'https'}.contains(uri.scheme) ||
        uri.userInfo.isNotEmpty ||
        uri.query.isNotEmpty ||
        uri.fragment.isNotEmpty) {
      throw ArgumentError(
        'A integração PI4 requer um endereço local em debug.',
      );
    }
    return uri.replace(path: '${uri.path.replaceFirst(RegExp(r'/+$'), '')}/');
  }

  Future<http.Response> send(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, Object?>? data,
    String? token,
  }) async {
    final relative = Uri(pathSegments: path.split('/'), queryParameters: query);
    final request = http.Request(method, _baseUri.resolveUri(relative))
      ..followRedirects = false
      ..headers['Accept'] = 'application/json';
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    if (data != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(data);
    }
    try {
      return await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(_requestTimeout);
    } on TimeoutException {
      throw const ApiTransportError(
        'REQUEST_TIMEOUT',
        'A API demorou demasiado tempo a responder. Tente novamente.',
      );
    } on http.ClientException {
      throw const ApiTransportError(
        'NETWORK_ERROR',
        'Não foi possível ligar à API PI4. Verifique a ligação.',
      );
    }
  }

  void dispose() {
    if (_ownsClient) _client.close();
  }
}
