import 'package:flutter/material.dart';

void main() {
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
  int _indiceAtual = 1; // Inicia no botão central (página principal)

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
      body: Center(
        // O texto mudará dependendo da aba selecionada
        child: Text(
          _indiceAtual == 0
              ? 'Página: Banco de Dados'
              : _indiceAtual == 1
              ? 'Página: Enviar Dados'
              : 'Página: Calendário',
          style: const TextStyle(fontSize: 18),
        ),
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _indiceAtual,
        onTap: (indice) {
          setState(() {
            _indiceAtual = indice;
          });
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.storage), // Ícone de banco de dados
            label: 'Dados',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.send), // Ícone de enviar dados
            label: 'Principal',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.calendar_today), // Ícone de calendário
            label: 'Calendário',
          ),
        ],
      ),
    );
  }
}
