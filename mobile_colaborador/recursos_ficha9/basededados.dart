import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import 'servidor.dart';

class Basededados {
  static final Basededados _instance = Basededados._internal();
  static Database? _database;

  factory Basededados() {
    return _instance;
  }

  Basededados._internal();

  String _gerarSalt() {
    final aleatorio = Random.secure();
    final valores = List<int>.generate(16, (_) => aleatorio.nextInt(256));
    return base64Url.encode(valores);
  }

  String _calcularHash(String password, [String? saltExistente]) {
    final salt = saltExistente ?? _gerarSalt();
    final hash = sha256.convert(utf8.encode(salt + password)).toString();
    return '$salt:$hash';
  }

  bool _verificarPassword(String password, String hashGuardado) {
    final partes = hashGuardado.split(':');
    if (partes.length != 2) return false;
    final novoHash = _calcularHash(password, partes[0]);
    return novoHash == hashGuardado;
  }

  Future<int> adicionarUtilizador(
    String login,
    String password,
    Map<String, dynamic> dadosLogin,
  ) async {
    final databaseToUse = await database;
    return await databaseToUse.rawInsert(
      '''
      INSERT INTO utilizadores
        (login, password_hash, token, nome, perfil, cliente_id)
      VALUES (?, ?, ?, ?, ?, ?)
      ''',
      [
        login,
        _calcularHash(password),
        dadosLogin['token'] as String,
        dadosLogin['nome'] as String?,
        dadosLogin['perfil'] as String?,
        dadosLogin['cliente_id'] as int?,
      ],
    );
  }

  Future<void> _definirSessaoAtiva(String login) async {
    final bd = await database;
    await bd.rawUpdate('UPDATE utilizadores SET sessao_ativa = 0');
    await bd.rawUpdate(
      'UPDATE utilizadores SET sessao_ativa = 1 WHERE login = ?',
      [login],
    );
  }

  Future<bool> validarUtilizador(String login, String password) async {
    final bd = await database;
    final resultado = await bd.rawQuery(
      'SELECT password_hash FROM utilizadores WHERE login = ?',
      [login],
    );

    if (resultado.isNotEmpty) {
      // DEBUG temporário -- remover depois de diagnosticado.
      debugPrint('[DEBUG] "$login" já existe localmente -- a validar '
          'por hash local, sem contactar o servidor.');
      final hashGuardado = resultado.first['password_hash'] as String;
      final valido = _verificarPassword(password, hashGuardado);
      debugPrint('[DEBUG] hash local coincide? $valido');
      if (valido) {
        await _definirSessaoAtiva(login);
      }
      return valido;
    }

    debugPrint('[DEBUG] "$login" não existe localmente -- a contactar '
        'o servidor...');
    const servidor = Servidor(url: 'http://193.137.7.56:8000/laboratorio');
    final dadosLogin = await servidor.login(login, password);
    debugPrint('[DEBUG] resposta do servidor: $dadosLogin');
    if (dadosLogin == null) {
      return false;
    }

    await adicionarUtilizador(login, password, dadosLogin);
    await _definirSessaoAtiva(login);
    return true;
  }

  Future<void> terminarSessao() async {
    final bd = await database;
    await bd.rawUpdate('UPDATE utilizadores SET sessao_ativa = 0');
  }

  Future<Map<String, dynamic>?> obterUtilizadorAtivo() async {
    final bd = await database;
    final resultado = await bd.rawQuery(
      'SELECT * FROM utilizadores WHERE sessao_ativa = 1 LIMIT 1',
    );
    return resultado.isNotEmpty ? resultado.first : null;
  }

  // Aula 10 -- Sincronização no Arranque: guarda o "servidor_em" devolvido
  // pelo último /sync/, para ser enviado como "desde" no pedido seguinte.
  Future<void> atualizarUltimaSincronizacao(String servidorEm) async {
    final bd = await database;
    await bd.rawUpdate(
      'UPDATE utilizadores SET ultima_sincronizacao = ? '
      'WHERE sessao_ativa = 1',
      [servidorEm],
    );
  }

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    String path = join(await getDatabasesPath(), 'bdpdm_v2.db');
    return await openDatabase(
      path,
      version: 5,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await _criarTodasAsTabelas(db);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    await _criarTodasAsTabelas(db);
  }

  // As duas chamadas de ciclo de vida (instalação nova e atualização de
  // uma já existente) criam sempre as mesmas tabelas -- juntar tudo aqui
  // evita esquecer uma delas num dos dois sítios.
  Future<void> _criarTodasAsTabelas(Database db) async {
    await _criarTabelaUtilizadores(db);
    await _criarTabelaClientes(db);
    await _criarTabelaMedicos(db);
    await _criarTabelaMedicoCliente(db);
    await _criarTabelaUtilizadoresLab(db);
    await _criarTabelaMateriais(db);
    await _criarTabelaPacientes(db);
    await _criarTabelaTrabalhos(db);
    await _criarTabelaTrabalhoDentes(db);
    await _criarTabelaTrabalhoMaterialEnviado(db);
    await _criarTabelaEtapas(db);
    await _criarTabelaNotas(db);
    await _criarTabelaFicheiros(db);
    await _criarTabelaNotificacoes(db);
  }

  Future<void> _criarTabelaUtilizadores(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS utilizadores (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        login TEXT NOT NULL UNIQUE,
        password_hash TEXT NOT NULL,
        token TEXT,
        nome TEXT,
        perfil TEXT,
        cliente_id INTEGER,
        ultima_sincronizacao TEXT,
        sessao_ativa INTEGER NOT NULL DEFAULT 0
      )
    ''');
  }

  // A partir daqui: uma tabela local por secção do JSON devolvido por
  // /sync/ (Aula 9) -- mesmos nomes de campos, chave primária igual ao
  // id do servidor, para o upsert em guardarDadosSync funcionar sempre
  // por INSERT OR REPLACE.

  Future<void> _criarTabelaClientes(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS clientes (
        id INTEGER PRIMARY KEY,
        tipo_cliente TEXT,
        medico_id INTEGER,
        nome TEXT,
        nif TEXT,
        email TEXT,
        telefone TEXT,
        morada TEXT,
        ativo INTEGER,
        criado_em TEXT,
        atualizado_em TEXT
      )
    ''');
  }

  Future<void> _criarTabelaMedicos(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS medicos (
        id INTEGER PRIMARY KEY,
        nome TEXT,
        cedula TEXT,
        email TEXT,
        telefone TEXT,
        ativo INTEGER,
        criado_em TEXT,
        atualizado_em TEXT
      )
    ''');
  }

  Future<void> _criarTabelaMedicoCliente(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS medico_cliente (
        medico_id INTEGER,
        cliente_id INTEGER,
        atualizado_em TEXT,
        PRIMARY KEY (medico_id, cliente_id)
      )
    ''');
  }

  // Secção "utilizadores" do /sync/ -- nome diferente da tabela de sessão
  // (utilizadores) para não haver colisão.
  Future<void> _criarTabelaUtilizadoresLab(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS utilizadores_lab (
        id INTEGER PRIMARY KEY,
        cliente_id INTEGER,
        nome TEXT,
        email TEXT,
        perfil TEXT,
        permissao_rececionista INTEGER,
        ativo INTEGER,
        criado_em TEXT,
        atualizado_em TEXT
      )
    ''');
  }

  Future<void> _criarTabelaMateriais(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS materiais (
        id INTEGER PRIMARY KEY,
        nome TEXT,
        descricao TEXT,
        ativo INTEGER,
        criado_em TEXT,
        atualizado_em TEXT
      )
    ''');
  }

  Future<void> _criarTabelaPacientes(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS pacientes (
        id INTEGER PRIMARY KEY,
        codigo TEXT,
        nome TEXT,
        sexo TEXT,
        data_nascimento TEXT,
        idade INTEGER,
        criado_em TEXT,
        atualizado_em TEXT
      )
    ''');
  }

  Future<void> _criarTabelaTrabalhos(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS trabalhos (
        id INTEGER PRIMARY KEY,
        codigo TEXT,
        cliente_id INTEGER,
        medico_responsavel_id INTEGER,
        criado_por_utilizador_id INTEGER,
        aceite_por_utilizador_id INTEGER,
        paciente_id INTEGER,
        tipo_trabalho TEXT,
        natureza TEXT,
        estado TEXT,
        material_id INTEGER,
        cor TEXT,
        sistema_odontograma TEXT,
        data_criacao TEXT,
        data_aceitacao TEXT,
        data_limite TEXT,
        data_proxima_consulta TEXT,
        data_finalizacao TEXT,
        atualizado_em TEXT
      )
    ''');
  }

  Future<void> _criarTabelaTrabalhoDentes(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS trabalho_dentes (
        trabalho_id INTEGER,
        numero_dente INTEGER,
        atualizado_em TEXT,
        PRIMARY KEY (trabalho_id, numero_dente)
      )
    ''');
  }

  Future<void> _criarTabelaTrabalhoMaterialEnviado(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS trabalho_material_enviado (
        trabalho_id INTEGER PRIMARY KEY,
        descricao TEXT,
        envio_previsto TEXT,
        atualizado_em TEXT
      )
    ''');
  }

  // Esta tabela serve dois propósitos: guarda o que vem do /sync/ (Aula
  // 9) E suporta o padrão outbox da Aula 10 -- por isso tem a coluna
  // extra pendente_envio, que não existe no servidor.
  Future<void> _criarTabelaEtapas(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS etapas (
        id INTEGER PRIMARY KEY,
        trabalho_id INTEGER,
        nome TEXT,
        estado TEXT,
        colaborador_id INTEGER,
        inicio TEXT,
        fim TEXT,
        resultado TEXT,
        encaminhado_para_id INTEGER,
        justificacao_standby TEXT,
        criado_em TEXT,
        atualizado_em TEXT,
        pendente_envio INTEGER NOT NULL DEFAULT 0
      )
    ''');
  }

  Future<void> _criarTabelaNotas(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS notas (
        id INTEGER PRIMARY KEY,
        trabalho_id INTEGER,
        etapa_id INTEGER,
        autor_id INTEGER,
        texto TEXT,
        visibilidade TEXT,
        criado_em TEXT,
        atualizado_em TEXT
      )
    ''');
  }

  Future<void> _criarTabelaFicheiros(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ficheiros (
        id INTEGER PRIMARY KEY,
        trabalho_id INTEGER,
        nome TEXT,
        tipo TEXT,
        visibilidade TEXT,
        url TEXT,
        criado_em TEXT,
        atualizado_em TEXT
      )
    ''');
  }

  Future<void> _criarTabelaNotificacoes(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS notificacoes (
        id INTEGER PRIMARY KEY,
        utilizador_id INTEGER,
        trabalho_id INTEGER,
        titulo TEXT,
        mensagem TEXT,
        criado_em TEXT,
        lida INTEGER,
        atualizado_em TEXT
      )
    ''');
  }

  // Aula 9/10 -- passa o JSON completo do /sync/ para as tabelas locais,
  // uma secção de cada vez, dentro de uma única transação.
  Future<void> guardarDadosSync(Map<String, dynamic> dados) async {
    final bd = await database;

    await bd.transaction((txn) async {
      await _guardarLista(txn, 'clientes', dados['clientes']);
      await _guardarLista(txn, 'medicos', dados['medicos']);
      await _guardarLista(txn, 'medico_cliente', dados['medico_cliente']);
      await _guardarLista(txn, 'utilizadores_lab', dados['utilizadores']);
      await _guardarLista(txn, 'materiais', dados['materiais']);
      await _guardarLista(txn, 'pacientes', dados['pacientes']);
      await _guardarLista(txn, 'trabalhos', dados['trabalhos']);
      await _guardarLista(txn, 'trabalho_dentes', dados['trabalho_dentes']);
      await _guardarLista(
        txn,
        'trabalho_material_enviado',
        dados['trabalho_material_enviado'],
      );
      await _guardarLista(txn, 'etapas', dados['etapas']);
      await _guardarLista(txn, 'notas', dados['notas']);
      await _guardarLista(txn, 'ficheiros', dados['ficheiros']);
      await _guardarLista(txn, 'notificacoes', dados['notificacoes']);
    });
  }

  Future<void> _guardarLista(
    Transaction txn,
    String tabela,
    dynamic linhas,
  ) async {
    if (linhas == null) return;
    for (final linha in linhas as List) {
      final valores = Map<String, dynamic>.from(linha as Map);
      valores.updateAll(
        (chave, valor) => valor is bool ? (valor ? 1 : 0) : valor,
      );

      // Aula 10 -- a etapas tem uma coluna (pendente_envio) que o
      // servidor não conhece. Sem isto, um INSERT OR REPLACE vindo do
      // /sync/ apagava a marca de "ainda não enviada" de uma alteração
      // local que estivesse à espera de ser enviada.
      if (tabela == 'etapas') {
        final atual = await txn.rawQuery(
          'SELECT pendente_envio FROM etapas WHERE id = ?',
          [valores['id']],
        );
        if (atual.isNotEmpty) {
          valores['pendente_envio'] = atual.first['pendente_envio'];
        }
      }

      final colunas = valores.keys.join(', ');
      final interrogacoes = List.filled(valores.length, '?').join(', ');
      await txn.rawInsert(
        'INSERT OR REPLACE INTO $tabela ($colunas) VALUES ($interrogacoes)',
        valores.values.toList(),
      );
    }
  }

  // Aula 10 -- Envio de Dados (padrão outbox). Assume-se que a etapa já
  // existe localmente (veio de um /sync/ anterior) -- só se atualiza o
  // que o colaborador alterou e marca-se como pendente de envio.
  //
  // "resultado" não é texto livre -- no servidor é um enum
  // (RESULTADO_ETAPA_CHOICES: encaminhado/finalizado/standby). Marcar
  // uma etapa como "concluída" só faz sentido com "finalizado", por
  // isso fica fixo aqui -- o ecrã não escolhe o valor.
  Future<void> marcarEtapaConcluida(int etapaId) async {
    final bd = await database;
    await bd.rawUpdate(
      "UPDATE etapas SET estado = 'concluida', resultado = 'finalizado', "
      'pendente_envio = 1 WHERE id = ?',
      [etapaId],
    );
  }

  // Ecrã Colaborador -- etapas ainda não terminadas, já prontas a mostrar
  // (mesmo princípio do obterTrabalhos: é a Basededados que formata, não
  // o ecrã).
  Future<List<String>> obterEtapasPorConcluir() async {
    final bd = await database;
    final linhas = await bd.rawQuery(
      "SELECT id, trabalho_id, nome, estado FROM etapas "
      "WHERE estado != 'concluida' AND estado != 'cancelada' "
      "ORDER BY atualizado_em DESC",
    );
    return linhas
        .map((e) => '#${e['id']} -- ${e['nome']} '
            '(trabalho ${e['trabalho_id']}) -- ${e['estado']}')
        .toList();
  }

  Future<List<Map<String, dynamic>>> obterEtapasPendentes() async {
    final bd = await database;
    return bd.rawQuery('SELECT * FROM etapas WHERE pendente_envio = 1');
  }

  Future<void> marcarEtapaEnviada(int etapaId) async {
    final bd = await database;
    await bd.rawUpdate(
      'UPDATE etapas SET pendente_envio = 0 WHERE id = ?',
      [etapaId],
    );
  }

  Future<void> enviarAlteracoesPendentes(String token) async {
    const servidor = Servidor(url: 'http://193.137.7.56:8000/laboratorio');
    final pendentes = await obterEtapasPendentes();
    for (final etapa in pendentes) {
      final ok = await servidor.atualizarEtapa(
        token,
        etapa['id'] as int,
        etapa,
      );
      if (ok) {
        await marcarEtapaEnviada(etapa['id'] as int);
      }
    }
  }
}
