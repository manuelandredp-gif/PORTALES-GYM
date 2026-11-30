import 'package:flutter/material.dart';

import 'workout_effort_field.dart';

typedef WorkoutSetEdit = ({String weight, String reps, String effort});

/// Corrige peso, repeticiones y esfuerzo de una serie ya guardada.
class WorkoutSetEditDialog extends StatefulWidget {
  const WorkoutSetEditDialog({super.key, required this.set});
  final Map<String, Object?> set;

  @override
  State<WorkoutSetEditDialog> createState() => _WorkoutSetEditDialogState();
}

class _WorkoutSetEditDialogState extends State<WorkoutSetEditDialog> {
  late final _weight = TextEditingController(
    text: '${widget.set['weight_kg'] ?? ''}'.replaceAll(RegExp(r'\.0$'), ''),
  );
  late final _reps = TextEditingController(text: '${widget.set['reps'] ?? ''}');
  late String _effort = widget.set['rpe'] as String? ?? 'Justo';

  @override
  void dispose() {
    _weight.dispose();
    _reps.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Corregir serie ${widget.set['set_number'] ?? ''}'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _weight,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Peso (kg)'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _reps,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Repeticiones'),
          ),
          const SizedBox(height: 12),
          WorkoutEffortField(
            value: _effort,
            onChanged: (value) => setState(() => _effort = value),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop<WorkoutSetEdit>(context, (
          weight: _weight.text,
          reps: _reps.text,
          effort: _effort,
        )),
        child: const Text('Guardar cambios'),
      ),
    ],
  );
}
