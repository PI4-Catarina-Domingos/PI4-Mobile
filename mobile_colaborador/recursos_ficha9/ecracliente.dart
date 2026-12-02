import 'dart:async';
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
  Timer? _temporizador;
  bool _aSincronizar = false;

  // Aula 10 -- sincronização "de tempos a tempos": além do pull-to-refresh,
  // um temporizador periódico tenta sincronizar sozinho, sem o utilizador
  // ter de fazer nada. Dois minutos chega para mostrar o comportamento
  // sem gastar rede/bateria a mais -- em produção este valor pode ser
  // maior, ou substituído por "app volta ao 1º plano".
  static const _intervaloSincronizacao = Duration(minutes: 2);

  @override
  void initState() {
    super.initState();
    _futureJson = _obterJson();
    _temporizador = Timer.periodic(
      _intervaloSincronizacao,
      (_) => _sincronizar(),
    );
  }

  @override
  void dispose() {
    _temporizador?.cancel();
    super.dispose();
  }

  Future<String> _obterJson() async {
    final ativo = await Basededados().obterUtilizadorAtivo();
    if (ativo == null) {
      throw Exception('Sem sessão ativa.');
    }
    const servidor = Servidor(url: 'http://193.137.7.56:8000/laboratorio');
    // Aula 10 -- envia-se "desde" com o que já tínhamos guardado, para a
    // resposta trazer só o que mudou desde a última sincronização.
    final dados = await servidor.sincronizar(
      ativo['token'] as String,
      desde: ativo['ultima_sincronizacao'] as String?,
    );
    // Aula 9/10 -- os dados passam a ficar gravados nas tabelas locais,
    // não só mostrados no ecrã.
    await Basededados().guardarDadosSync(dados);
    await Basededados().atualizarUltimaSincronizacao(
      dados['servidor_em'] as String,
    );
    return const JsonEncoder.withIndent('  ').convert(dados);
  }

  // Rotina comum ao pull-to-refresh e ao temporizador -- com proteção
  // para não sobrepor pedidos se um deles disparar enquanto o anterior
  // ainda está a decorrer.
  Future<void> _sincronizar() async {
    if (_aSincronizar || !mounted) return;
    _aSincronizar = true;
    final novoFuture = _obterJson();
    setState(() {
      _futureJson = novoFuture;
    });
    try {
      await novoFuture;
    } catch (_) {
      // o erro já é mostrado pelo FutureBuilder
    } finally {
      _aSincronizar = false;
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Cliente')),
        drawer: const MeuDrawer(),
        body: RefreshIndicator(
          onRefresh: _sincronizar,
          child: FutureBuilder<String>(
            future: _futureJson,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return ListView(
                  children: const [
                    SizedBox(height: 200),
                    Center(child: CircularProgressIndicator()),
                  ],
                );
              }
              if (snapshot.hasError) {
                return ListView(
                  children: [
                    const SizedBox(height: 200),
                    Center(child: Text('Erro: ${snapshot.error}')),
                  ],
                );
              }
              return VisualizadorTexto(texto: snapshot.data!);
            },
          ),
        ),
      );
}
