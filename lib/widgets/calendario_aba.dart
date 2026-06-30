import 'dart:io';

import 'package:csv/csv.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';

import '../helpers/database_helper.dart';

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
    _filtrarGastos();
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
      ['ID', 'Nome', 'Valor', 'Data'],
      ..._todosGastosPeriodo.map(
        (gasto) => [gasto['id'], gasto['nome'], gasto['valor'], gasto['data']],
      ),
    ];

    final String csvData = ListToCsvConverter().convert(linhas);

    final directory = await getTemporaryDirectory();
    final path = directory.path;
    final fileName =
        'gastos_${DateFormat('yyyy-MM-dd').format(_dataInicio)}_${DateFormat('yyyy-MM-dd').format(_dataFim)}.csv';
    final file = File('$path/$fileName');
    await file.writeAsString(csvData);

    try {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('CSV salvo em: ${file.path}')));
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
