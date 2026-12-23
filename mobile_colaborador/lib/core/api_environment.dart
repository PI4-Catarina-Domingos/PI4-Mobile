import 'package:flutter/foundation.dart';

/// No implicit staging or production endpoints. A local build can only use
/// cleartext in debug on the developer machine or Android emulator bridge.
abstract final class ApiEnvironment {
  static const name = String.fromEnvironment('PI4_ENV', defaultValue: 'local');
  static const _localHosts = {'localhost', '127.0.0.1', '::1', '10.0.2.2'};

  static Uri endpoint(
    String value, {
    String environment = name,
    bool debug = kDebugMode,
  }) {
    final uri = Uri.tryParse(value.trim());
    if (uri == null ||
        !uri.hasAuthority ||
        uri.host.isEmpty ||
        uri.authority.contains('@') ||
        uri.hasQuery ||
        uri.hasFragment ||
        !const {'/api/v1', '/api/v1/'}.contains(uri.path)) {
      throw ArgumentError('Endereço da API inválido.');
    }

    final local = _localHosts.contains(uri.host);
    final allowed = switch (environment) {
      'local' =>
        debug && (uri.scheme == 'https' || (local && uri.scheme == 'http')),
      'staging' || 'production' =>
        uri.scheme == 'https' &&
            !local &&
            RegExp(r'^(?:[a-z0-9](?:[a-z0-9-]*[a-z0-9])?\.)+[a-z]{2,}$')
                .hasMatch(uri.host),
      _ => false,
    };
    if (!allowed) {
      throw ArgumentError('O endereço da API não corresponde ao ambiente.');
    }
    return uri.replace(path: '/api/v1/');
  }
}
