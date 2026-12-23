import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'api_environment.dart';

class ApiTransportError implements Exception {
  const ApiTransportError(this.code, this.message);

  final String code;
  final String message;
}

Future<Uint8List> readBoundedBytes(Stream<List<int>> chunks, int limit) async {
  final bytes = BytesBuilder(copy: false);
  await for (final chunk in chunks) {
    if (bytes.length + chunk.length > limit) {
      throw const ApiTransportError(
        'SIZE_LIMIT',
        'Tamanho do ficheiro inválido.',
      );
    }
    bytes.add(chunk);
  }
  return bytes.takeBytes();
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
    int? maxResponseBytes,
  ]) async {
    Future<http.Response> read(http.StreamedResponse response) async {
      if (maxResponseBytes == null) return http.Response.fromStream(response);
      if (response.statusCode != 200) {
        await response.stream.listen(null).cancel();
        return http.Response('', response.statusCode);
      }
      final bytes = await readBoundedBytes(response.stream, maxResponseBytes);
      return http.Response.bytes(
        bytes,
        response.statusCode,
        headers: response.headers,
      );
    }

    Future<http.Response> send([String? key]) {
      if (key != null) request.headers['Idempotency-Key'] = key;
      return _client.send(request).then(read).timeout(_requestTimeout);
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
  }) : _baseUri = ApiEnvironment.endpoint(baseUrl),
       _client = client ?? http.Client(),
       _ownsClient = client == null;

  final Uri _baseUri;
  final http.Client _client;
  final bool _ownsClient;
  final Duration _requestTimeout;

  Future<http.Response> send(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, Object?>? data,
    String? token,
    int? maxResponseBytes,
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
      return await _dispatch(request, path, token, data, maxResponseBytes);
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
    final parts = path.split('/');
    if (parts.any(
      (part) =>
          part.isEmpty ||
          part == '.' ||
          part == '..' ||
          part.contains(r'\') ||
          part.contains('%') ||
          part.contains(':'),
    )) {
      throw const ApiTransportError('INVALID_PATH', 'Caminho da API inválido.');
    }
    final relative = Uri(pathSegments: parts, queryParameters: query);
    return _baseUri.resolveUri(relative);
  }

  void dispose() {
    if (_ownsClient) _client.close();
  }
}
