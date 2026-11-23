import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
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
      final hashGuardado = resultado.first['password_hash'] as String;
      final valido = _verificarPassword(password, hashGuardado);
      if (valido) {
        await _definirSessaoAtiva(login);
      }
      return valido;
    }

    const servidor = Servidor(url: 'http://193.137.7.56:8000/laboratorio');
    final dadosLogin = await servidor.login(login, password);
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

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    String path = join(await getDatabasesPath(), 'bdpdm_v2.db');
    return await openDatabase(
      path,
      version: 3,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    await _criarTabelaUtilizadores(db);
  }

  Future<void> _onCreate(Database db, int version) async {
    await _criarTabelaUtilizadores(db);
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
}