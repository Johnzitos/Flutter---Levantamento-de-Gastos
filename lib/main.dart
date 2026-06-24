import 'dart:io';

import 'package:csv/csv.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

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
    final dbPath = await sqflite.getDatabasesPath();
    final caminho = p.join(dbPath, nomeArquivo);

    return sqflite.openDatabase(caminho, version: 1, onCreate: _criarBanco);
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
    // Retorna o total ou 0.0 se for nulo (nenhum gasto no mês)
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

  // ATENÇÃO: Este método é para uso exclusivo em testes para garantir isolamento.
  @visibleForTesting
  void resetDatabaseForTest() {
    _database = null;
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

  // Este método força a recriação dos widgets das abas de dados e calendário,
  // garantindo que eles busquem os dados mais recentes do banco de dados.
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

class FormularioEnvio extends StatefulWidget {
  final VoidCallback onGastoAdicionado;

  const FormularioEnvio({super.key, required this.onGastoAdicionado});

  @override
  State<FormularioEnvio> createState() => _FormularioEnvioState();
}

class _FormularioEnvioState extends State<FormularioEnvio> {
  final TextEditingController _nomeController = TextEditingController();
  final TextEditingController _valorController = TextEditingController();
  DateTime _dataSelecionada = DateTime.now();
  double _gastoMensal = 0.0;

  @override
  void initState() {
    super.initState();
    _carregarGastoMensal();
  }

  void _carregarGastoMensal() async {
    final total = await DatabaseHelper.instance.buscarGastoMensal();
    if (!mounted) return;
    setState(() => _gastoMensal = total);
  }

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
    final String rawValor = _valorController.text.trim();
    String valorTexto = rawValor.replaceAll(RegExp(r'[^0-9,\.-]'), '');
    if (valorTexto.contains(',') && valorTexto.contains('.')) {
      valorTexto = valorTexto.replaceAll('.', '');
    }
    valorTexto = valorTexto.replaceAll(',', '.');
    final double? valor = double.tryParse(valorTexto);
    final String dataFormatada = DateFormat(
      'yyyy-MM-dd',
    ).format(_dataSelecionada);

    if (nome.isEmpty || valor == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Preencha os campos corretamente.')),
      );
      return;
    }

    try {
      await DatabaseHelper.instance.inserirGasto(nome, valor, dataFormatada);
      widget
          .onGastoAdicionado(); // Notifica a tela inicial para recarregar os outros widgets
      _carregarGastoMensal(); // Atualiza o gasto mensal após a inserção
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gasto registrado com sucesso!')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Erro ao salvar: $e')));
      return;
    }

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

  Color _getCorGasto(double valor) {
    if (valor >= 2000) {
      return Colors.red;
    } else if (valor > 1200) {
      return Colors.orange;
    } else if (valor > 500) {
      return Colors.amber.shade700;
    } else {
      return Colors.green;
    }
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
              hintText: 'Ex: Luz, Água, Internet',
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
              hintText: 'Ex: 120,50',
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
          const SizedBox(height: 24),
          Center(
            child: RichText(
              text: TextSpan(
                style: Theme.of(context).textTheme.titleMedium,
                children: <TextSpan>[
                  const TextSpan(text: 'Gasto Mensal Atualizado: '),
                  TextSpan(
                    text:
                        'R\$ ${_gastoMensal.toStringAsFixed(2).replaceAll('.', ',')}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: _getCorGasto(_gastoMensal),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const Spacer(), // Empurra o botão para o final da tela
          ElevatedButton(
            onPressed: _enviarDados,
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.primary,
              foregroundColor: Theme.of(context).colorScheme.onPrimary,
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

class CalendarioAba extends StatefulWidget {
  const CalendarioAba({super.key});

  @override
  State<CalendarioAba> createState() => _CalendarioAbaState();
}

class _CalendarioAbaState extends State<CalendarioAba> {
  DateTime _dataInicio = DateTime(DateTime.now().year, DateTime.now().month, 1);
  DateTime _dataFim = DateTime.now();
  double _somaPeriodo = 0.0;
  List<Map<String, dynamic>> _todosGastosPeriodo = [];
  List<Map<String, dynamic>> _gastosFiltradosPeriodo = [];
  final TextEditingController _buscaController = TextEditingController();
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _buscarDadosPeriodo();
    _buscaController.addListener(_filtrarGastos);
  }

  @override
  void dispose() {
    _buscaController.removeListener(_filtrarGastos);
    _buscaController.dispose();
    super.dispose();
  }

  Future<void> _buscarDadosPeriodo() async {
    setState(() => _isLoading = true);

    final dataInicioStr = DateFormat('yyyy-MM-dd').format(_dataInicio);
    final dataFimStr = DateFormat('yyyy-MM-dd').format(_dataFim);

    final gastos = await DatabaseHelper.instance.buscarGastosPorIntervalo(
      dataInicioStr,
      dataFimStr,
    );
    final soma = await DatabaseHelper.instance.calcularSomaPorIntervalo(
      dataInicioStr,
      dataFimStr,
    );

    if (!mounted) return;

    setState(() {
      _todosGastosPeriodo = gastos;
      _gastosFiltradosPeriodo = gastos;
      _somaPeriodo = soma;
      _isLoading = false;
    });
    _filtrarGastos(); // Aplica o filtro atual após carregar os dados
  }

  void _filtrarGastos() {
    final termoBusca = _buscaController.text.toLowerCase();
    setState(() {
      _gastosFiltradosPeriodo = _todosGastosPeriodo.where((gasto) {
        final nome = gasto['nome'].toString().toLowerCase();
        return nome.contains(termoBusca);
      }).toList();
    });
  }

  Future<void> _selecionarIntervalo(BuildContext context) async {
    final intervalo = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      initialDateRange: DateTimeRange(start: _dataInicio, end: _dataFim),
    );

    if (intervalo != null) {
      setState(() {
        _dataInicio = intervalo.start;
        _dataFim = intervalo.end;
      });
      _buscarDadosPeriodo();
    }
  }

  Color _getCorGasto(double valor) {
    if (valor >= 2000) {
      return Colors.red;
    } else if (valor > 1200) {
      return Colors.orange;
    } else if (valor > 500) {
      return Colors.amber.shade700;
    } else {
      return Colors.green;
    }
  }

  Future<void> _exportarCSV() async {
    if (_todosGastosPeriodo.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Não há dados para exportar no período selecionado.'),
        ),
      );
      return;
    }

    final List<List<dynamic>> linhas = [
      ['ID', 'Nome', 'Valor', 'Data'], // Cabeçalhos
      ..._todosGastosPeriodo.map(
        (gasto) => [gasto['id'], gasto['nome'], gasto['valor'], gasto['data']],
      ),
    ];

    final String csvData = const ListToCsvConverter().convert(linhas);

    final directory = await getTemporaryDirectory();
    final path = directory.path;
    final fileName =
        'gastos_${DateFormat('yyyy-MM-dd').format(_dataInicio)}_${DateFormat('yyyy-MM-dd').format(_dataFim)}.csv';
    final file = File('$path/$fileName');
    await file.writeAsString(csvData);

    try {
      if (Platform.isLinux) {
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('CSV salvo em: ${file.path}')));
      } else {
        final result = await SharePlus.instance.share(
          ShareParams(
            subject: 'Relatório de Gastos',
            text: 'Arquivo CSV gerado e disponível em anexo.',
            files: [XFile(file.path)],
          ),
        );

        if (result.status == ShareResultStatus.unavailable) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Compartilhamento indisponível. Salvo em: ${file.path}',
              ),
            ),
          );
        }
      }
    } on UnimplementedError {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('CSV salvo em: ${file.path}')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('CSV salvo em: ${file.path}. Erro: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('dd/MM/yyyy');

    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: ElevatedButton.icon(
              onPressed: () => _selecionarIntervalo(context),
              icon: const Icon(Icons.date_range),
              label: Text(
                '${dateFormat.format(_dataInicio)} - ${dateFormat.format(_dataFim)}',
              ),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _buscaController,
            decoration: const InputDecoration(
              labelText: 'Buscar Gasto por Nome no Período',
              hintText: 'Ex: Luz, Água...',
              prefixIcon: Icon(Icons.search),
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 20),
          Card(
            elevation: 4,
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                  const Text(
                    'Total Gasto no Período',
                    style: TextStyle(fontSize: 18),
                  ),
                  const SizedBox(height: 8),
                  if (_isLoading)
                    const CircularProgressIndicator()
                  else
                    Text(
                      'R\$ ${_somaPeriodo.toStringAsFixed(2).replaceAll('.', ',')}',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: _getCorGasto(_somaPeriodo),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: _exportarCSV,
            icon: const Icon(Icons.download),
            label: const Text('Exportar para CSV'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.primary,
              foregroundColor: Theme.of(context).colorScheme.onPrimary,
            ),
          ),
          const Divider(height: 30),
          const Text(
            'Detalhes do Período',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _gastosFiltradosPeriodo.isEmpty
                ? Center(
                    child: Text(
                      _todosGastosPeriodo.isEmpty
                          ? 'Nenhum gasto encontrado no período.'
                          : 'Nenhum resultado para sua busca.',
                      textAlign: TextAlign.center,
                    ),
                  )
                : ListView.builder(
                    itemCount: _gastosFiltradosPeriodo.length,
                    itemBuilder: (context, index) {
                      final gasto = _gastosFiltradosPeriodo[index];
                      return ListTile(
                        title: Text(gasto['nome']),
                        subtitle: Text(
                          dateFormat.format(DateTime.parse(gasto['data'])),
                        ),
                        trailing: Text(
                          'R\$ ${(gasto['valor'] as num).toStringAsFixed(2).replaceAll('.', ',')}',
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

// Aba de Leitura dos Dados do SQLite
class ListaDados extends StatefulWidget {
  const ListaDados({super.key});

  @override
  State<ListaDados> createState() => _ListaDadosState();
}

class _ListaDadosState extends State<ListaDados> {
  final TextEditingController _buscaController = TextEditingController();
  List<Map<String, dynamic>> _todosGastos = [];
  List<Map<String, dynamic>> _gastosFiltrados = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _carregarGastos();
    _buscaController.addListener(_filtrarGastos);
  }

  Future<void> _carregarGastos() async {
    final data = await DatabaseHelper.instance.buscarGastos();
    if (!mounted) return;
    setState(() {
      _todosGastos = data;
      _gastosFiltrados = data;
      _isLoading = false;
    });
  }

  void _filtrarGastos() {
    final termoBusca = _buscaController.text.toLowerCase();
    setState(() {
      _gastosFiltrados = _todosGastos.where((gasto) {
        final nome = gasto['nome'].toString().toLowerCase();
        return nome.contains(termoBusca);
      }).toList();
    });
  }

  @override
  void dispose() {
    _buscaController.removeListener(_filtrarGastos);
    _buscaController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: TextField(
            controller: _buscaController,
            decoration: const InputDecoration(
              labelText: 'Buscar Gasto por Nome',
              hintText: 'Ex: Luz, Água, Internet',
              prefixIcon: Icon(Icons.search),
              border: OutlineInputBorder(),
            ),
          ),
        ),
        Expanded(
          child: _gastosFiltrados.isEmpty
              ? Center(
                  child: Text(
                    _todosGastos.isEmpty
                        ? 'Nenhum gasto registrado.'
                        : 'Nenhum resultado encontrado para a sua busca.',
                  ),
                )
              : ListView.builder(
                  itemCount: _gastosFiltrados.length,
                  itemBuilder: (context, index) {
                    final gasto = _gastosFiltrados[index];
                    final DateTime dataRaw = DateTime.parse(gasto['data']);
                    final String dataBR = DateFormat(
                      'dd/MM/yyyy',
                    ).format(dataRaw);
                    final double valorGasto = (gasto['valor'] as num)
                        .toDouble();

                    return ListTile(
                      leading: const Icon(
                        Icons.monetization_on,
                        color: Colors.green,
                      ),
                      title: Text(gasto['nome']),
                      subtitle: Text(dataBR),
                      trailing: Text(
                        'R\$ ${valorGasto.toStringAsFixed(2).replaceAll('.', ',')}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
