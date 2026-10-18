import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../data/feature_providers.dart';
import '../../../../design_system/design_system.dart';
import '../../nutrition/nutrition_controller.dart';
import '../../training/training_providers.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(workoutSyncProvider);
    final member = ref.watch(memberContextProvider).value;
    final routine = ref.watch(routineProvider);
    final nutrition = ref.watch(nutritionControllerProvider);
    return MobilePage(
      children: [
        GymHero(
          title: member == null
              ? 'Tu espacio de entrenamiento'
              : 'Hola, ${member.name.split(' ').first}',
          description: 'Tu entrenamiento y alimentación, a mano.',
          image: GymImages.athlete(member?.sex),
        ),
        _TrainingFeature(
          title: routine.value?.title ?? 'Tu próxima sesión',
          detail: routine.isLoading
              ? 'Cargando tu rutina…'
              : routine.hasError
              ? 'Consulta tu rutina o vuelve a intentar cargarla.'
              : routine.value == null
              ? 'Prepara un plan para comenzar y adaptarlo con tu entrenador.'
              : '${routine.value!.days.length} días en tu plan de entrenamiento.',
          ready: routine.value != null,
        ),
        const SizedBox(height: 32),
        Text('Para tu día', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 16),
        MobileActionRow(
          icon: Icons.restaurant_menu,
          title: 'Tu alimentación',
          detail: nutrition.isLoading
              ? 'Cargando tu plan de comidas…'
              : nutrition.hasError
              ? 'Consulta tu plan o vuelve a intentar cargarlo.'
              : nutrition.value?.plan == null
              ? 'Prepara tus comidas con recetas y porciones para ti.'
              : '${nutrition.value!.plan!.actualKcal.toStringAsFixed(0)} kcal en tus comidas.',
          onTap: () => context.go('/nutricion'),
        ),
        MobileActionRow(
          icon: Icons.qr_code_scanner,
          title: 'Máquinas y asistencia',
          detail: 'Escanea el QR para consultar una máquina o registrar tu entrada.',
          onTap: () => context.push('/escanear'),
        ),
        MobileActionRow(
          icon: Icons.local_fire_department_outlined,
          title: 'Mi constancia',
          detail: 'Tus días en el gym, tus rachas y un impulso para seguir.',
          onTap: () => context.push('/asistencia'),
        ),
        const SizedBox(height: 12),
        Text(
          'Si necesitas adaptar un ejercicio, consulta a tu entrenador.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

class _TrainingFeature extends StatelessWidget {
  const _TrainingFeature({
    required this.title,
    required this.detail,
    required this.ready,
  });
  final String title, detail;
  final bool ready;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ink = theme.colorScheme.onPrimary;
    return FilledButton.icon(
      onPressed: () => context.go('/rutinas'),
      icon: const Icon(Icons.fitness_center, size: 32),
      label: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: theme.textTheme.titleLarge?.copyWith(color: ink),
            ),
            const SizedBox(height: 8),
            Text(
              detail,
              style: theme.textTheme.bodySmall?.copyWith(color: ink),
            ),
            const SizedBox(height: 8),
            Text(
              ready ? 'Ver mi entrenamiento' : 'Ir a mi entrenamiento',
              style: theme.textTheme.labelMedium?.copyWith(color: ink),
            ),
          ],
        ),
      ),
    );
  }
}
