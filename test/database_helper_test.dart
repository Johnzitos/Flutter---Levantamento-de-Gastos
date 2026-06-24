import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:calculator/main.dart';

void main() {
  // Inicializa o FFI do sqflite para testes em desktop (Windows/Linux/MacOS)
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  // Garante um banco de dados limpo para cada teste
  tearDown(() async {
    final dbPath = await sqflite.getDatabasesPath();
    final caminho = p.join(dbPath, 'calculadora_gastos.db');
    if (File(caminho).existsSync()) {
      final db = await DatabaseHelper.instance.database;
      await db.close();
      await deleteDatabase(caminho);
    }
    // Reseta a instância do singleton para evitar contaminação entre testes
    DatabaseHelper.instance.resetDatabaseForTest();
  });

  test('inserir e buscar gasto no SQLite', () async {
    final id = await DatabaseHelper.instance.inserirGasto(
      'Teste Unidade',
      99.90,
      '2026-06-24',
    );

    expect(id, greaterThan(0));

    final gastos = await DatabaseHelper.instance.buscarGastos();
    expect(gastos, isNotEmpty);
    expect(gastos.first['nome'], 'Teste Unidade');
    expect(gastos.first['valor'], 99.90);
    expect(gastos.first['data'], '2026-06-24');
  });

  test('buscar e somar gastos por intervalo de datas', () async {
    // Arrange: Inserir múltiplos gastos com datas diferentes
    await DatabaseHelper.instance.inserirGasto(
      'Gasto Fora 1',
      50.0,
      '2026-05-31',
    );
    await DatabaseHelper.instance.inserirGasto(
      'Gasto Dentro 1',
      100.0,
      '2026-06-01',
    );
    await DatabaseHelper.instance.inserirGasto(
      'Gasto Dentro 2',
      200.50,
      '2026-06-15',
    );
    await DatabaseHelper.instance.inserirGasto(
      'Gasto Dentro 3',
      300.0,
      '2026-06-30',
    );
    await DatabaseHelper.instance.inserirGasto(
      'Gasto Fora 2',
      400.0,
      '2026-07-01',
    );

    const dataInicio = '2026-06-01';
    const dataFim = '2026-06-30';

    // Act: Buscar gastos no intervalo
    final gastosNoIntervalo = await DatabaseHelper.instance
        .buscarGastosPorIntervalo(dataInicio, dataFim);

    // Assert: Verificar se os gastos corretos foram retornados
    expect(gastosNoIntervalo.length, 3);
    expect(
      gastosNoIntervalo.map((g) => g['nome']),
      containsAll(['Gasto Dentro 1', 'Gasto Dentro 2', 'Gasto Dentro 3']),
    );
    expect(
      gastosNoIntervalo.map((g) => g['nome']),
      isNot(contains('Gasto Fora 1')),
    );

    // Act: Calcular a soma no intervalo
    final somaNoIntervalo = await DatabaseHelper.instance
        .calcularSomaPorIntervalo(dataInicio, dataFim);

    // Assert: Verificar se a soma está correta
    expect(somaNoIntervalo, 100.0 + 200.50 + 300.0);
  });
}
