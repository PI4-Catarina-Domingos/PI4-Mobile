import 'package:http/http.dart' as http;
import 'dart:convert';

class Servidor {
  const Servidor({required this.url});

  final String url;

  Future<Map<String, dynamic>?> login(
    String email,
    String password,
  ) async {
    final resultado = await http.post(
      Uri.parse('$url/login/'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email, 'password': password}),
    );

    if (resultado.statusCode == 200) {
      return jsonDecode(resultado.body) as Map<String, dynamic>;
    }
    if (resultado.statusCode == 401) {
      return null;
    }
    throw Exception(
      'Erro inesperado do servidor (${resultado.statusCode}).',
    );
  }

  // Aula 10 -- "desde" é opcional: só entra no URL quando já há um valor
  // guardado localmente (ultima_sincronizacao). Sem ele, pede-se tudo.
  Future<Map<String, dynamic>> sincronizar(
    String token, {
    String? desde,
  }) async {
    final query = desde != null
        ? '?desde=${Uri.encodeQueryComponent(desde)}'
        : '';
    final resultado = await http.get(
      Uri.parse('$url/sync/$query'),
      headers: {'Authorization': 'Token $token'},
    );

    if (resultado.statusCode == 200) {
      return jsonDecode(resultado.body) as Map<String, dynamic>;
    }
    throw Exception('Erro ao sincronizar (${resultado.statusCode}).');
  }

  // Aula 10 -- envio de dados para a API (padrão outbox). Esta rota
  // (PATCH /etapas/<id>/) ainda não existe no django_api_lab -- é a
  // próxima peça a construir no servidor. Até lá, este pedido falha e
  // a alteração fica pendente localmente, para se tentar outra vez depois.
  Future<bool> atualizarEtapa(
    String token,
    int etapaId,
    Map<String, dynamic> dados,
  ) async {
    try {
      final resultado = await http.patch(
        Uri.parse('$url/etapas/$etapaId/'),
        headers: {
          'Authorization': 'Token $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'estado': dados['estado'],
          'resultado': dados['resultado'],
        }),
      );
      return resultado.statusCode == 200;
    } catch (_) {
      // sem rede, ou servidor em baixo -- fica pendente para mais tarde
      return false;
    }
  }
}
