import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../data/feature_providers.dart';
import '../../nutrition/nutrition_controller.dart';
import '../../training/training_providers.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(workoutSyncProvider);
    final member = ref.watch(memberContextProvider).value;
    final routine = ref.watch(routineProvider).value;
    final plan = ref.watch(nutritionControllerProvider).value?.plan;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(
          'Hola, ${member?.name ?? 'socio'}',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        Text(member?.gymName ?? 'Tu gimnasio'),
        const SizedBox(height: 24),
        Card(
          child: ListTile(
            leading: const Icon(Icons.fitness_center),
            title: const Text('Tu entrenamiento'),
            subtitle: Text(routine?.title ?? 'Prepara tu rutina para comenzar'),
            onTap: () => context.go('/rutinas'),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.restaurant),
            title: const Text('Tu alimentación'),
            subtitle: Text(
              plan == null
                  ? 'Prepara tu plan de comidas'
                  : '${plan.actualKcal.toStringAsFixed(0)} kcal en tus comidas',
            ),
            onTap: () => context.go('/nutricion'),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.qr_code_scanner),
            title: const Text('Máquinas y asistencia'),
            subtitle: const Text('Escanea el QR de tu gimnasio'),
            onTap: () => context.push('/escanear'),
          ),
        ),
        const SizedBox(height: 24),
        const Text(
          'Entrena a tu ritmo. Consulta al entrenador si necesitas adaptar tus ejercicios.',
        ),
      ],
    );
  }
}
