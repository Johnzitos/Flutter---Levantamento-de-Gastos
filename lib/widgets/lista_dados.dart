import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../helpers/database_helper.dart';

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
