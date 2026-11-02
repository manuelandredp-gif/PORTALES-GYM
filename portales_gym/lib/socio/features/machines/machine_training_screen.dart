import 'package:flutter/material.dart';

import '../../../design_system/design_system.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../data/feature_providers.dart';
import '../../../data/providers.dart';

final machineTargetsProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, code) async {
      final uid = await ref.watch(identidadSesionProvider.future);
      if (uid == null) return [];
      final result = await ref
          .watch(machineRepositoryProvider)
          .workoutTargets(code);
      if (result.falloOnull != null) throw result.falloOnull!;
      return result.valorOnull!;
    }, retry: (_, _) => null);

class MachineTrainingScreen extends ConsumerWidget {
  const MachineTrainingScreen({super.key, required this.code});
  final String code;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Ejercicios de esta máquina')),
    body: ref
        .watch(machineTargetsProvider(code))
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Revisa la conexión y que la máquina pertenezca a tu gimnasio.',
                ),
                TextButton(
                  onPressed: () => ref.invalidate(machineTargetsProvider(code)),
                  child: const Text('Reintentar'),
                ),
                TextButton(
                  onPressed: () => context.go('/rutinas'),
                  child: const Text('Abrir mi rutina guardada'),
                ),
              ],
            ),
          ),
          data: (targets) => MobilePage(
            children: [
              if (targets.isEmpty) ...[
                const Text(
                  'No hay ejercicios de esta máquina en tu rutina vigente. Consulta al entrenador.',
                ),
                TextButton(
                  onPressed: () => context.go('/rutinas'),
                  child: const Text('Ver mi rutina'),
                ),
              ],
              for (final target in targets)
                Card(
                  child: ListTile(
                    title: Text(target['name'] as String),
                    subtitle: Text(target['day_name'] as String),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.go(
                      Uri(
                        path: '/rutinas/sesion/${target['day_id']}',
                        queryParameters: {
                          'ejercicio': target['exercise_id'] as String,
                        },
                      ).toString(),
                    ),
                  ),
                ),
            ],
          ),
        ),
  );
}
