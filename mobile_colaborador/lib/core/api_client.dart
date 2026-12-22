import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class ApiTransportError implements Exception {
  const ApiTransportError(this.code, this.message);

  final String code;
  final String message;
}

abstract interface class OperationJournal {
  Future<http.Response> track(
    String token,
    String work,
    String action,
    int? revision,
    Future<http.Response> Function(String key) submit,
  );
}

class Pi4ApiClient {
  OperationJournal? journal;
  String get origin => _baseUri.toString();
  Future<http.Response> _dispatch(
    http.BaseRequest request,
    String path,
    String? token, [
    Map<String, Object?>? body,
  ]) async {
    Future<http.Response> send([String? key]) {
      if (key != null) request.headers['Idempotency-Key'] = key;
      return _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(_requestTimeout);
    }

    final parts = path.split('/');
    final tracker = journal;
    if (tracker != null &&
        request.method == 'POST' &&
        token != null &&
        parts.length == 3 &&
        parts.first == 'works' &&
        const {
          'execution-commands',
          'notes',
          'documents',
        }.contains(parts.last)) {
      return tracker.track(
        token,
        parts[1],
        body?['action'] as String? ??
            (parts.last == 'notes' ? 'NOTE' : 'DOCUMENT'),
        body?['expectedRevision'] as int?,
        send,
      );
    }
    return send();
  }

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
    final secure = uri?.scheme == 'https';
    final localDebugHttp =
        uri?.scheme == 'http' &&
        kDebugMode &&
        uri != null &&
        localHosts.contains(uri.host);
    if (uri == null ||
        !uri.hasAuthority ||
        !{'http', 'https'}.contains(uri.scheme) ||
        (!secure && !localDebugHttp) ||
        uri.userInfo.isNotEmpty ||
        uri.query.isNotEmpty ||
        uri.fragment.isNotEmpty) {
      throw ArgumentError(
        'Use HTTPS na API; HTTP só é permitido para hosts locais em debug.',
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
    final request = http.Request(method, _requestUri(path, query))
      ..followRedirects = false
      ..headers['Accept'] = 'application/json';
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    if (data != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(data);
    }
    try {
      return await _dispatch(request, path, token, data);
    } on TimeoutException {
      throw const ApiTransportError(
        'REQUEST_TIMEOUT',
        'A API demorou demasiado tempo a responder. Tente novamente.',
      );
    } on http.ClientException {
      throw const ApiTransportError(
        'NETWORK_ERROR',
        'Não foi possível ligar ao serviço do laboratório. Verifique a ligação.',
      );
    }
  }

  Future<http.Response> upload(
    String path, {
    required String token,
    required String fieldName,
    required String fileName,
    required Uint8List bytes,
    Map<String, String>? fields,
  }) async {
    final request = http.MultipartRequest('POST', _requestUri(path, null))
      ..followRedirects = false
      ..headers['Accept'] = 'application/json'
      ..headers['Authorization'] = 'Bearer $token'
      ..fields.addAll(fields ?? {})
      ..files.add(
        http.MultipartFile.fromBytes(fieldName, bytes, filename: fileName),
      );
    try {
      return await _dispatch(request, path, token);
    } on TimeoutException {
      throw const ApiTransportError(
        'REQUEST_TIMEOUT',
        'A API demorou demasiado tempo a responder. Tente novamente.',
      );
    } on http.ClientException {
      throw const ApiTransportError(
        'NETWORK_ERROR',
        'Não foi possível ligar ao serviço do laboratório. Verifique a ligação.',
      );
    }
  }

  Uri _requestUri(String path, Map<String, String>? query) {
    final relative = Uri(pathSegments: path.split('/'), queryParameters: query);
    return _baseUri.resolveUri(relative);
  }

  void dispose() {
    if (_ownsClient) _client.close();
  }
}
