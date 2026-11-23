import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import 'schema.dart';

class Basededados {
  static final Basededados instance = Basededados._init();

  static Database? _database;

  Basededados._init();

  Future<Database> get database async {
    if (_database != null) return _database!;

    _database = await _initDB('laboratorio_ficha8.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 1,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        for (final sql in schemaSQL) {
          await db.execute(sql);
        }
      },
    );
  }

  Future<List<Map<String, dynamic>>> listarTabelas() async {
    final db = await database;

    return await db.rawQuery(
      "SELECT name FROM sqlite_master "
      "WHERE type = 'table' AND name NOT LIKE 'sqlite_%' "
      "ORDER BY name",
    );
  }

  Future<int> contarRegistos(String tabela) async {
    final db = await database;

    final tabelas = await listarTabelas();
    final existe = tabelas.any((t) => t['name'] == tabela);

    if (!existe) {
      throw ArgumentError('Tabela inexistente: $tabela');
    }

    final resultado = await db.rawQuery(
      'SELECT COUNT(*) AS total FROM "$tabela"',
    );

    return resultado.first['total'] as int;
  }

  Future<void> fechar() async {
    if (_database != null) {
      await _database!.close();
      _database = null;
    }
  }
}
