import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:calculator/main.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  // Garante um banco de dados limpo e reseta o singleton após cada teste
  tearDown(() async {
    final dbPath = await getDatabasesPath();
    final caminho = p.join(dbPath, 'calculadora_gastos.db');
    if (File(caminho).existsSync()) {
      final db = await DatabaseHelper.instance.database;
      await db.close();
      await deleteDatabase(caminho);
    }
    DatabaseHelper.instance.resetDatabaseForTest();
  });

  testWidgets('envia gasto e exibe snackbar sem erro', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const CalculadoraApp());
    await tester.pumpAndSettle();

    final nomeField = find.byType(TextField).at(0);
    final valorField = find.byType(TextField).at(1);
    final enviarButton = find.text('ENVIAR');

    expect(nomeField, findsOneWidget);
    expect(valorField, findsOneWidget);
    expect(enviarButton, findsOneWidget);

    await tester.enterText(nomeField, 'Teste debug');
    await tester.enterText(valorField, '50,00');

    await tester.tap(enviarButton);
    await tester.pumpAndSettle(const Duration(seconds: 2));

    final exception = tester.takeException();
    print('widget exception: $exception');
    expect(exception, isNull);
    expect(find.text('Gasto registrado com sucesso!'), findsOneWidget);
  });
}
