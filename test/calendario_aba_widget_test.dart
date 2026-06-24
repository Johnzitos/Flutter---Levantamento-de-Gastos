import 'dart:io';

import 'package:calculator/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  // Setup sqflite_common_ffi para testes em desktop
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  // Garante um banco de dados limpo e reseta o singleton após cada teste
  tearDown(() async {
    final dbPath = await getDatabasesPath();
    final caminho = p.join(dbPath, 'calculadora_gastos.db');
    if (File(caminho).existsSync()) {
      // O banco de dados pode estar aberto, então precisamos fechá-lo antes de deletar.
      // A maneira mais segura é resetar a instância e deixar o próximo teste criar um novo.
      final db = await DatabaseHelper.instance.database;
      await db.close();
      await deleteDatabase(caminho);
    }
    DatabaseHelper.instance.resetDatabaseForTest();
  });

  // Helper para renderizar o widget em um ambiente de teste
  Future<void> pumpCalendarioAba(WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: CalendarioAba())),
    );
  }

  testWidgets(
    'CalendarioAba exibe dados e total corretamente para o mês atual',
    (WidgetTester tester) async {
      // Arrange: Inserir dados de teste no banco de dados
      // Usamos datas relativas ao mês atual para o teste ser robusto
      final hoje = DateTime.now();
      final primeiroDiaDoMes = DateTime(hoje.year, hoje.month, 1);
      final dataNoMes = DateFormat('yyyy-MM-dd').format(primeiroDiaDoMes);
      final dataForaDoMes = DateFormat(
        'yyyy-MM-dd',
      ).format(DateTime(hoje.year, hoje.month - 1, 1));

      await DatabaseHelper.instance.inserirGasto(
        'Conta de Luz',
        150.50,
        dataNoMes,
      );
      await DatabaseHelper.instance.inserirGasto('Internet', 99.90, dataNoMes);
      await DatabaseHelper.instance.inserirGasto(
        'Supermercado Antigo',
        450.0,
        dataForaDoMes,
      );

      // Act: Renderizar o widget
      await pumpCalendarioAba(tester);

      // Assert: Verificar o estado de carregamento inicial
      expect(find.byType(CircularProgressIndicator), findsNWidgets(2));
      await tester.pumpAndSettle();

      // Assert: Verificar se os dados do mês atual são exibidos corretamente
      expect(find.text('R\$ 250,40'), findsOneWidget);
      expect(find.text('Conta de Luz'), findsOneWidget);
      expect(find.text('Internet'), findsOneWidget);
      expect(find.text('Supermercado Antigo'), findsNothing);
    },
  );

  testWidgets('CalendarioAba filtra os resultados da busca no período', (
    WidgetTester tester,
  ) async {
    // Arrange
    final hoje = DateTime.now();
    final dataNoMes = DateFormat('yyyy-MM-dd').format(hoje);
    await DatabaseHelper.instance.inserirGasto(
      'Conta de Luz',
      150.50,
      dataNoMes,
    );
    await DatabaseHelper.instance.inserirGasto(
      'Conta de Água',
      80.00,
      dataNoMes,
    );
    await DatabaseHelper.instance.inserirGasto(
      'Internet Fibra',
      99.90,
      dataNoMes,
    );

    await pumpCalendarioAba(tester);
    await tester.pumpAndSettle();

    // Act: Digitar no campo de busca
    final searchField = find.byType(TextField).first;
    await tester.enterText(searchField, 'Conta');
    await tester.pump();

    // Assert: Verificar se a lista foi filtrada, mas o total permanece o mesmo
    expect(find.text('R\$ 330,40'), findsOneWidget); // 150.50 + 80.00 + 99.90
    expect(find.byType(ListTile), findsNWidgets(2));
    expect(find.text('Conta de Luz'), findsOneWidget);
    expect(find.text('Conta de Água'), findsOneWidget);
    expect(find.text('Internet Fibra'), findsNothing);
  });
}
