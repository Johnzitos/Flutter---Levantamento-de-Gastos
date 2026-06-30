import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../helpers/database_helper.dart';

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
      widget.onGastoAdicionado();
      _carregarGastoMensal();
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
          const Spacer(),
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
