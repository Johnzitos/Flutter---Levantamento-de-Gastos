import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('calculadora_gastos.db');
    return _database!;
  }

  Future<Database> _initDB(String nomeArquivo) async {
    final dbPath = await getDatabasesPath();
    final caminho = p.join(dbPath, nomeArquivo);

    return openDatabase(caminho, version: 1, onCreate: _criarBanco);
  }

  Future _criarBanco(Database db, int version) async {
    await db.execute('''
      CREATE TABLE gastos (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nome TEXT NOT NULL,
        valor REAL NOT NULL,
        data TEXT NOT NULL
      )
    ''');
  }

  Future<int> inserirGasto(String nome, double valor, String data) async {
    final db = await instance.database;
    return await db.insert('gastos', {
      'nome': nome,
      'valor': valor,
      'data': data,
    });
  }

  Future<List<Map<String, dynamic>>> buscarGastos() async {
    final db = await instance.database;
    return await db.query('gastos', orderBy: 'data DESC, id DESC');
  }

  Future<double> buscarGastoMensal() async {
    final db = await instance.database;
    final mesAnoAtual = DateFormat('yyyy-MM').format(DateTime.now());
    final resultado = await db.rawQuery(
      "SELECT SUM(valor) as total FROM gastos WHERE strftime('%Y-%m', data) = ?",
      [mesAnoAtual],
    );

    final total = resultado.first['total'];
    return (total as num?)?.toDouble() ?? 0.0;
  }

  Future<List<Map<String, dynamic>>> buscarGastosPorIntervalo(
    String dataInicio,
    String dataFim,
  ) async {
    final db = await instance.database;
    return await db.query(
      'gastos',
      where: 'data BETWEEN ? AND ?',
      whereArgs: [dataInicio, dataFim],
      orderBy: 'data DESC, id DESC',
    );
  }

  Future<double> calcularSomaPorIntervalo(
    String dataInicio,
    String dataFim,
  ) async {
    final db = await instance.database;
    final resultado = await db.rawQuery(
      "SELECT SUM(valor) as total FROM gastos WHERE data BETWEEN ? AND ?",
      [dataInicio, dataFim],
    );

    final total = resultado.first['total'];
    return (total as num?)?.toDouble() ?? 0.0;
  }

  @visibleForTesting
  void resetDatabaseForTest() {
    _database = null;
  }
}
