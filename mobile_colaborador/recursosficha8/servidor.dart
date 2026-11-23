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
  Future<Map<String, dynamic>> sincronizar(String token) async {
  final resultado = await http.get(
    Uri.parse('$url/sync/'),
    headers: {'Authorization': 'Token $token'},
  );

  if (resultado.statusCode == 200) {
    return jsonDecode(resultado.body) as Map<String, dynamic>;
  }
  throw Exception('Erro ao sincronizar (${resultado.statusCode}).');
}
}