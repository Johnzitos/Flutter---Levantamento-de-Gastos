import 'dart:io';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:path/path.dart' as p;

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  if (Platform.isWindows || Platform.isLinux) {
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

// Inicialização e Gerenciamento do Banco de Dados SQLite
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

    return await openDatabase(caminho, version: 1, onCreate: _criarBanco);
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
      'valor': valor, // Inserido como REAL (float de dupla precisão)
      'data': data,
    });
  }

  Future<List<Map<String, dynamic>>> buscarGastos() async {
    final db = await instance.database;
    return await db.query('gastos', orderBy: 'data DESC');
  }
}

class TelaInicial extends StatefulWidget {
  const TelaInicial({super.key});

  @override
  State<TelaInicial> createState() => _TelaInicialState();
}

class _TelaInicialState extends State<TelaInicial> {
  int _indiceAtual = 1;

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
        return const ListaDados(); // Renderiza dados persistidos do SQLite
      case 1:
        return const FormularioEnvio();
      case 2:
        return const Center(child: Text('Página: Calendário'));
      default:
        return const SizedBox.shrink();
    }
  }
}

class FormularioEnvio extends StatefulWidget {
  const FormularioEnvio({super.key});

  @override
  State<FormularioEnvio> createState() => _FormularioEnvioState();
}

class _FormularioEnvioState extends State<FormularioEnvio> {
  final TextEditingController _nomeController = TextEditingController();
  final TextEditingController _valorController = TextEditingController();
  DateTime _dataSelecionada = DateTime.now();

  void _selecionarData() async {
    final DateTime? dataEscolhida = await showDatePicker(
      context: context,
      initialDate: _dataSelecionada,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );

    if (dataEscolhida != null && dataEscolhida != _dataSelecionada) {
      setState(() {
        _dataSelecionada = dataEscolhida;
      });
    }
  }

  void _enviarDados() async {
    final String nome = _nomeController.text.trim();
    // Converte vírgula em ponto e faz o parse do valor para float (double)
    final double? valor = double.tryParse(
      _valorController.text.replaceAll(',', '.'),
    );
    final String dataFormatada = DateFormat(
      'yyyy-MM-dd',
    ).format(_dataSelecionada);

    if (nome.isEmpty || valor == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Preencha os campos corretamente.')),
      );
      return;
    }

    // Persistência direta no SQLite
    await DatabaseHelper.instance.inserirGasto(nome, valor, dataFormatada);

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Gasto registrado com sucesso!')),
    );

    _nomeController.clear();
    _valorController.clear();
    setState(() {
      _dataSelecionada = DateTime.now();
    });
    FocusScope.of(context).unfocus();
  }

  @override
  void dispose() {
    _nomeController.dispose();
    _valorController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _nomeController,
            decoration: const InputDecoration(
              labelText: 'Nome da Conta',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.description),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _valorController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Valor (R\$)',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.attach_money),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Data: ${DateFormat('dd/MM/yyyy').format(_dataSelecionada)}',
                  style: const TextStyle(fontSize: 16),
                ),
              ),
              TextButton.icon(
                onPressed: _selecionarData,
                icon: const Icon(Icons.edit_calendar),
                label: const Text('Alterar Data'),
              ),
            ],
          ),
          const Spacer(),
          ElevatedButton(
            onPressed: _enviarDados,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text(
              'ENVIAR',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}

// Aba de Leitura dos Dados do SQLite
class ListaDados extends StatelessWidget {
  const ListaDados({super.key});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: DatabaseHelper.instance.buscarGastos(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return const Center(child: Text('Nenhum gasto registrado.'));
        }

        final gastos = snapshot.data!;

        return ListView.builder(
          itemCount: gastos.length,
          itemBuilder: (context, index) {
            final gasto = gastos[index];
            final DateTime dataRaw = DateTime.parse(gasto['data']);
            final String dataBR = DateFormat('dd/MM/yyyy').format(dataRaw);
            final double valorGasto = gasto['valor'];

            return ListTile(
              leading: const Icon(Icons.monetization_on, color: Colors.green),
              title: Text(gasto['nome']),
              subtitle: Text(dataBR),
              trailing: Text(
                'R\$ ${valorGasto.toStringAsFixed(2)}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            );
          },
        );
      },
    );
  }
}
