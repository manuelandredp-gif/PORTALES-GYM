import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../operations/admin_operations_providers.dart';

final machineExerciseOptionsProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, id) async {
      await ref.watch(identidadSesionProvider.future);
      final result = await ref
          .watch(adminOperationsProvider)
          .machineExercises(id);
      if (result.falloOnull != null) throw result.falloOnull!;
      return result.valorOnull!;
    });

class MachineExercisesDialog extends ConsumerStatefulWidget {
  const MachineExercisesDialog({super.key, required this.machineId});
  final String machineId;
  @override
  ConsumerState<MachineExercisesDialog> createState() =>
      _MachineExercisesDialogState();
}

class _MachineExercisesDialogState
    extends ConsumerState<MachineExercisesDialog> {
  final Map<String, bool> _changes = {};
  bool _busy = false;
  String? _error;
  Future<void> _save(List<Map<String, dynamic>> options) async {
    if (_busy) return;
    setState(() => _busy = true);
    final result = await ref.read(adminOperationsProvider).call(
      'admin_set_machine_exercises',
      {
        'p_machine': widget.machineId,
        'p_exercises': [
          for (final e in options)
            if (_changes[e['id']] ?? e['selected'] == true) e['id'] as String,
        ],
      },
    );
    if (!mounted) return;
    if (result.esExito) {
      ref.invalidate(machineExerciseOptionsProvider(widget.machineId));
      Navigator.of(context).pop();
    } else {
      setState(() {
        _busy = false;
        _error = result.falloOnull?.mensaje;
      });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Ejercicios de esta máquina'),
    content: SizedBox(
      width: 460,
      height: 380,
      child: ref
          .watch(machineExerciseOptionsProvider(widget.machineId))
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => Center(
              child: TextButton(
                onPressed: () => ref.invalidate(
                  machineExerciseOptionsProvider(widget.machineId),
                ),
                child: const Text('Reintentar consulta'),
              ),
            ),
            data: (options) => Column(
              children: [
                const Text(
                  'Selecciona solo ejercicios aprobados por el entrenador para esta máquina.',
                ),
                if (_error != null) Text(_error!),
                Expanded(
                  child: ListView(
                    children: [
                      if (options.isEmpty)
                        const Text(
                          'Carga primero el catálogo de ejercicios del gimnasio.',
                        ),
                      for (final e in options)
                        CheckboxListTile(
                          title: Text(e['name'] as String),
                          value: _changes[e['id']] ?? e['selected'] == true,
                          onChanged: _busy
                              ? null
                              : (value) => setState(
                                  () => _changes[e['id'] as String] =
                                      value ?? false,
                                ),
                        ),
                    ],
                  ),
                ),
                FilledButton(
                  onPressed: _busy ? null : () => _save(options),
                  child: Text(_busy ? 'Guardando…' : 'Guardar vínculos'),
                ),
              ],
            ),
          ),
    ),
    actions: [
      TextButton(
        onPressed: _busy ? null : () => Navigator.of(context).pop(),
        child: const Text('Cancelar'),
      ),
    ],
  );
}
