import 'dart:async';

import 'package:flutter/material.dart';

import 'basededados.dart';
import 'drawer.dart';
import 'servidor.dart';
import 'listav.dart';

class EcraColaborador extends StatefulWidget {
  const EcraColaborador({super.key});

  @override
  State<EcraColaborador> createState() => _EcraColaboradorState();
}

class _EcraColaboradorState extends State<EcraColaborador> {
  late Future<List<String>> _futureTarefas;
  Timer? _temporizador;
  bool _aSincronizar = false;
  int? _indiceSelecionado;

  // Aula 10 -- sincronização "de tempos a tempos": além do pull-to-refresh,
  // um temporizador periódico tenta sincronizar sozinho, sem o utilizador
  // ter de fazer nada. Dois minutos chega para mostrar o comportamento
  // sem gastar rede/bateria a mais -- em produção este valor pode ser
  // maior, ou substituído por "app volta ao 1º plano".
  static const _intervaloSincronizacao = Duration(minutes: 2);

  @override
  void initState() {
    super.initState();
    _futureTarefas = _sincronizarEObterTarefas();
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

  Future<List<String>> _sincronizarEObterTarefas() async {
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
    // Aula 9/10 -- os dados passam a ficar gravados nas tabelas locais.
    await Basededados().guardarDadosSync(dados);
    await Basededados().atualizarUltimaSincronizacao(
      dados['servidor_em'] as String,
    );
    // Aula 10 -- aproveita-se cada sincronização para também tentar
    // despachar o que ainda esteja pendente de envio (padrão outbox).
    await Basededados().enviarAlteracoesPendentes(ativo['token'] as String);
    return Basededados().obterEtapasPorConcluir();
  }

  // Rotina comum ao pull-to-refresh e ao temporizador -- com proteção
  // para não sobrepor pedidos se um deles disparar enquanto o anterior
  // ainda está a decorrer.
  Future<void> _sincronizar() async {
    if (_aSincronizar || !mounted) return;
    _aSincronizar = true;
    final novoFuture = _sincronizarEObterTarefas();
    setState(() {
      _futureTarefas = novoFuture;
      _indiceSelecionado = null;
    });
    try {
      await novoFuture;
    } catch (_) {
      // o erro já é mostrado pelo FutureBuilder
    } finally {
      _aSincronizar = false;
    }
  }

  // Só relê a base de dados local, sem contactar o servidor -- usado
  // logo a seguir a marcar uma etapa como concluída, para a lista
  // reagir de imediato, sem esperar pela próxima sincronização.
  Future<void> _atualizarListaLocal() async {
    final tarefas = await Basededados().obterEtapasPorConcluir();
    if (!mounted) return;
    setState(() {
      _futureTarefas = Future.value(tarefas);
      _indiceSelecionado = null;
    });
  }

  // O id da etapa vem do início de cada linha formatada por
  // obterEtapasPorConcluir: "#<id> -- nome (trabalho X) -- estado".
  int _idDaEtapaSelecionada(List<String> itens) {
    final texto = itens[_indiceSelecionado!];
    return int.parse(texto.split(' ').first.substring(1));
  }

  // Aula 10 -- Envio de Dados para a API (padrão outbox): a alteração é
  // gravada logo localmente (pendente_envio = 1), a lista reage de
  // imediato, e só depois se tenta mesmo enviar ao servidor.
  //
  // "resultado" é um enum no servidor (encaminhado/finalizado/standby),
  // não texto livre -- por isso já não se pergunta nada ao colaborador
  // além de confirmar; marcarEtapaConcluida trata do valor certo.
  Future<void> _marcarEtapaConcluida(List<String> itens) async {
    if (_indiceSelecionado == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Seleciona primeiro uma etapa na lista.')),
      );
      return;
    }
    final etapaId = _idDaEtapaSelecionada(itens);

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Marcar etapa #$etapaId como concluída?'),
        content: const Text('O resultado fica registado como "finalizado".'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );

    if (confirmar != true) return;

    // 1. Grava-se sempre localmente primeiro.
    await Basededados().marcarEtapaConcluida(etapaId);

    // 2. A lista reage de imediato -- a etapa já não aparece como
    // "por concluir", sem esperar pela rede.
    await _atualizarListaLocal();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Etapa marcada localmente (pendente).')),
    );

    // 3. Só depois se tenta enviar o que ficou pendente. Como a rota
    // PATCH /etapas/<id>/ ainda não existe no servidor, isto falha por
    // agora e a etapa fica pendente -- é exatamente o comportamento
    // esperado do padrão outbox.
    final ativo = await Basededados().obterUtilizadorAtivo();
    if (ativo == null) return;
    await Basededados().enviarAlteracoesPendentes(ativo['token'] as String);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Colaborador')),
        drawer: const MeuDrawer(),
        body: FutureBuilder<List<String>>(
          future: _futureTarefas,
          builder: (context, snapshot) {
            final itens = snapshot.data ?? const <String>[];

            return Column(
              children: [
                // A listview ocupa só metade do ecrã.
                SizedBox(
                  height: MediaQuery.of(context).size.height / 2,
                  child: RefreshIndicator(
                    onRefresh: _sincronizar,
                    child: Builder(
                      builder: (context) {
                        if (snapshot.connectionState !=
                            ConnectionState.done) {
                          return ListView(
                            children: const [
                              SizedBox(height: 80),
                              Center(child: CircularProgressIndicator()),
                            ],
                          );
                        }
                        if (snapshot.hasError) {
                          return ListView(
                            children: [
                              const SizedBox(height: 80),
                              Center(child: Text('Erro: ${snapshot.error}')),
                            ],
                          );
                        }
                        if (itens.isEmpty) {
                          return ListView(
                            children: const [
                              SizedBox(height: 80),
                              Center(child: Text('Sem etapas por concluir.')),
                            ],
                          );
                        }
                        return ListaItens(
                          itens: itens,
                          indiceSelecionado: _indiceSelecionado,
                          onSelecionado: (indice) => setState(() {
                            _indiceSelecionado =
                                indice == _indiceSelecionado ? null : indice;
                          }),
                        );
                      },
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: ElevatedButton.icon(
                    onPressed: () => _marcarEtapaConcluida(itens),
                    icon: const Icon(Icons.check),
                    label: const Text('Marcar etapa selecionada como concluída'),
                  ),
                ),
              ],
            );
          },
        ),
      );
}
