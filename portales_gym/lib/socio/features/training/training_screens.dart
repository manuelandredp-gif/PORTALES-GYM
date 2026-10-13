import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/training.dart';
import 'training_providers.dart';
import '../../../data/feature_providers.dart';
import '../../../design_system/design_system.dart';

class RoutinesScreen extends ConsumerStatefulWidget {
  const RoutinesScreen({super.key});
  @override
  ConsumerState<RoutinesScreen> createState() => _RoutinesScreenState();
}

class _RoutinesScreenState extends ConsumerState<RoutinesScreen> {
  bool _busy = false;
  String? _error;
  Future<void> _generate() async {
    setState(() => _busy = true);
    final result = await ref.read(trainingRepositoryProvider).generateRoutine();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = result.falloOnull?.mensaje;
    });
    if (result.esExito) ref.invalidate(routineProvider);
  }

  @override
  Widget build(BuildContext context) => MobilePage(
    children: [
      GymHero(
        title: 'Tu entrenamiento',
        image: GymImages.athlete(ref.watch(memberContextProvider).value?.sex),
        description:
            'Elige un día, revisa tus ejercicios y registra tu sesión.',
      ),
      if (_error != null) Text(_error!),
      ref
          .watch(routineProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => FilledButton(
              onPressed: () => ref.invalidate(routineProvider),
              child: const Text('Reintentar'),
            ),
            data: (routine) => routine == null
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const MobileEmptyState(
                        icon: Icons.fitness_center,
                        title: 'Tu plan empieza aquí',
                        detail: 'Puedes comenzar con una plantilla de ejercicios del catálogo. Tu entrenador puede adaptarla.',
                      ),
                      FilledButton(
                        onPressed: _busy ? null : _generate,
                        child: Text(
                          _busy ? 'Preparando…' : 'Preparar mi rutina',
                        ),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        routine.title,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      Text(
                        routine.source == 'plantilla'
                            ? 'Plan generado con plantilla'
                            : 'Plan personalizado',
                      ),
                      const SizedBox(height: 24),
                      for (final day in routine.days)
                        MobileActionRow(
                          image: day.name.toLowerCase().contains('inferior')
                              ? GymImages.workoutLower
                              : day.name.toLowerCase().contains('superior')
                              ? GymImages.workoutUpper
                              : GymImages.background,
                          icon: Icons.fitness_center,
                          title: day.name,
                          eyebrow: 'Día ${day.index}',
                          detail:
                              '${day.items.length} ${day.items.length == 1 ? 'ejercicio' : 'ejercicios'}',
                          onTap: () => context.push('/rutinas/dia/${day.id}'),
                        ),
                    ],
                  ),
          ),
      const SizedBox(height: 24),
      MobileActionRow(
        icon: Icons.emoji_events_outlined,
        title: 'Mis récords',
        detail: 'Revisa tu progreso y logros',
        image: GymImages.background,
        onTap: () => context.push('/records'),
      ),
      MobileActionRow(
        icon: Icons.trending_up,
        title: 'Mantén la constancia',
        detail: 'Cada entrenamiento te acerca a tus objetivos.',
        image: GymImages.background,
        onTap: () => context.go('/progreso'),
      ),
    ],
  );
}

class TrainingDayScreen extends ConsumerWidget {
  const TrainingDayScreen({super.key, required this.dayId});
  final String dayId;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Entrenamiento del día')),
    body: ref
        .watch(routineProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) =>
              const Center(child: Text('No se pudo cargar la rutina.')),
          data: (routine) {
            final day = dayById(routine, dayId);
            if (day == null) {
              return const Center(child: Text('Este día no está disponible.'));
            }
            return MobilePage(
              children: [
                Text(
                  day.name,
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const Text(
                  'Calienta con movimientos suaves. Respeta tu recuperación y detente ante dolor.',
                ),
                const SizedBox(height: 24),
                for (final item in day.items)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.name,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(
                            '${item.sets} × ${item.reps} · descanso ${item.restSeconds} s',
                          ),
                          const SizedBox(height: 12),
                          Text(item.instructions),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: () => context.push('/rutinas/sesion/$dayId'),
                  child: const Text('Comenzar o retomar sesión'),
                ),
              ],
            );
          },
        ),
  );
}

TrainingDay? dayById(TrainingRoutine? routine, String id) {
  for (final day in routine?.days ?? <TrainingDay>[]) {
    if (day.id == id) return day;
  }
  return null;
}

class RecordsScreen extends ConsumerWidget {
  const RecordsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Mis récords')),
    body: ref
        .watch(recordsProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => Center(
            child: FilledButton(
              onPressed: () => ref.invalidate(recordsProvider),
              child: const Text('Reintentar'),
            ),
          ),
          data: (rows) => MobilePage(
            children: [
              if (rows.isEmpty)
                const Text(
                  'Tus mejores marcas aparecen al sincronizar las series con peso.',
                ),
              for (final row in rows)
                Card(
                  child: ListTile(
                    title: Text(
                      '${row['weight_kg']} kg · ${row['reps']} repeticiones',
                    ),
                    subtitle: Text('${row['achieved_on']}'),
                  ),
                ),
            ],
          ),
        ),
  );
}
