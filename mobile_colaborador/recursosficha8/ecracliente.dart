import 'dart:convert';

import 'package:flutter/material.dart';

import 'basededados.dart';
import 'drawer.dart';
import 'servidor.dart';
import 'mostrajson.dart';

class EcraCliente extends StatefulWidget {
  const EcraCliente({super.key});

  @override
  State<EcraCliente> createState() => _EcraClienteState();
}

class _EcraClienteState extends State<EcraCliente> {
  late Future<String> _futureJson;

  @override
  void initState() {
    super.initState();
    _futureJson = _obterJson();
  }

  Future<String> _obterJson() async {
    final ativo = await Basededados().obterUtilizadorAtivo();
    if (ativo == null) {
      throw Exception('Sem sessão ativa.');
    }
    const servidor = Servidor(url: 'http://193.137.7.56:8000/laboratorio');
    final dados = await servidor.sincronizar(ativo['token'] as String);
    return const JsonEncoder.withIndent('  ').convert(dados);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Cliente')),
        drawer: const MeuDrawer(),
        body: FutureBuilder<String>(
          future: _futureJson,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(child: Text('Erro: ${snapshot.error}'));
            }
            return VisualizadorTexto(texto: snapshot.data!);
          },
        ),
      );
}