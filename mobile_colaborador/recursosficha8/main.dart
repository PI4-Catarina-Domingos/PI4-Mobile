
import 'dart:convert';
import 'package:flutter/material.dart';
import 'servidor.dart';
void main() {
  runApp(const Ficha8App());
}

class Ficha8App extends StatelessWidget {
  const Ficha8App({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Ficha8Page(),
    );
  }
}

class Ficha8Page extends StatefulWidget {
  const Ficha8Page({super.key});

  @override
  State<Ficha8Page> createState() => _Ficha8PageState();
}

class _Ficha8PageState extends State<Ficha8Page> {
  final servidor = const Servidor(
    url: 'http://193.137.7.56:8000/laboratorio',
  );

  String resultado = 'Seleciona um perfil.';
  bool loading = false;

  Future<void> carregarDados(String email) async {
    setState(() {
      loading = true;
      resultado = '';
    });

    try {
      final login = await servidor
          .login(email, 'password123')
          .timeout(const Duration(seconds: 15));

      if (login == null) {
        throw Exception('Credenciais inválidas.');
      }

      final dados = await servidor
          .sincronizar(login['token'] as String)
          .timeout(const Duration(seconds: 15));

      if (!mounted) return;

      setState(() {
        resultado =
            const JsonEncoder.withIndent('  ').convert(dados);
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        resultado = 'Erro: $e';
      });
    } finally {
      if (mounted) {
        setState(() {
          loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('ADM — Ficha 8'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ElevatedButton(
              onPressed: loading
                  ? null
                  : () => carregarDados('admin1@laboratorio.pt'),
              child: const Text('Administrador'),
            ),
            ElevatedButton(
              onPressed: loading
                  ? null
                  : () => carregarDados(
                        'colaborador1@laboratorio.pt',
                      ),
              child: const Text('Colaborador'),
            ),
            ElevatedButton(
              onPressed: loading
                  ? null
                  : () => carregarDados('cliente7.1@exemplo.pt'),
              child: const Text('Cliente'),
            ),
            const Divider(),
            Expanded(
              child: loading
                  ? const Center(
                      child: CircularProgressIndicator(),
                    )
                  : SingleChildScrollView(
                      child: SelectableText(
                        resultado,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
