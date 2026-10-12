import 'package:flutter/material.dart';

import '../../../core/domain/services/barbell_plate_calculator.dart';

class BarbellTool extends StatefulWidget {
  const BarbellTool({super.key});
  @override
  State<BarbellTool> createState() => _BarbellToolState();
}

class _BarbellToolState extends State<BarbellTool> {
  final _total = TextEditingController(text: '20');
  CargaBarra? _load;
  String? _error;
  @override
  void dispose() {
    _total.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Discos para barra de 20 kg'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'El peso total incluye la barra. Confirma el peso de la barra y los discos disponibles con tu entrenador.',
          ),
          TextField(
            controller: _total,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Peso total (kg)'),
          ),
          if (_error != null) Text(_error!),
          if (_load != null) ...[
            Text(_load!.message),
            for (final group in _load!.platesPerSide)
              Text('${group.count} × ${group.plate} kg por lado'),
            if (_load!.remainderKg > 0)
              Text('No se cubren ${_load!.remainderKg} kg con estos discos.'),
          ],
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cerrar'),
      ),
      FilledButton(
        onPressed: () {
          final value = double.tryParse(_total.text.replaceAll(',', '.'));
          if (value == null || !value.isFinite || value < 20 || value > 1000) {
            setState(() => _error = 'Introduce entre 20 y 1000 kg.');
            return;
          }
          setState(() {
            _error = null;
            _load = BarbellPlateCalculator.calculate(value);
          });
        },
        child: const Text('Calcular'),
      ),
    ],
  );
}
