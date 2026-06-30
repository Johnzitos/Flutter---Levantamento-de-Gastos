import 'dart:io';

import 'package:flutter/material.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'widgets/formulario_envio.dart';
import 'widgets/calendario_aba.dart';
import 'widgets/lista_dados.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  runApp(const CalculadoraApp());
}

class CalculadoraApp extends StatelessWidget {
  const CalculadoraApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Calculadora de Gastos',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.green),
        useMaterial3: true,
      ),
      home: const TelaInicial(),
    );
  }
}

class TelaInicial extends StatefulWidget {
  const TelaInicial({super.key});

  @override
  State<TelaInicial> createState() => _TelaInicialState();
}

class _TelaInicialState extends State<TelaInicial> {
  int _indiceAtual = 1;
  Key _listaDadosKey = UniqueKey();
  Key _calendarioAbaKey = UniqueKey();

  void _refreshAllTabs() {
    setState(() {
      _listaDadosKey = UniqueKey();
      _calendarioAbaKey = UniqueKey();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.calendar_month),
            SizedBox(width: 8),
            Text('Contas Mensais'),
          ],
        ),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: _construirCorpo(),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _indiceAtual,
        onTap: (indice) {
          setState(() {
            _indiceAtual = indice;
          });
        },
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.storage), label: 'Dados'),
          BottomNavigationBarItem(icon: Icon(Icons.send), label: 'Principal'),
          BottomNavigationBarItem(
            icon: Icon(Icons.calendar_today),
            label: 'Calendário',
          ),
        ],
      ),
    );
  }

  Widget _construirCorpo() {
    switch (_indiceAtual) {
      case 0:
        return ListaDados(key: _listaDadosKey);
      case 1:
        return FormularioEnvio(onGastoAdicionado: _refreshAllTabs);
      case 2:
        return CalendarioAba(key: _calendarioAbaKey);
      default:
        return const SizedBox.shrink();
    }
  }
}
