import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/training.dart';
import 'training_providers.dart';
import 'training_error_state.dart';
import 'history_screen.dart';
import 'exercise_visuals.dart';
import '../../../design_system/design_system.dart';

export 'weekly_training_screen.dart' show RoutinesScreen;

class TrainingDayScreen extends ConsumerWidget {
  const TrainingDayScreen({super.key, required this.dayId});
  final String dayId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Entrenamiento del día')),
      body: ref
          .watch(routineProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => Center(
              child: TrainingErrorState(
                error: error,
                onRetry: () => ref.invalidate(routineProvider),
              ),
            ),
            data: (routine) {
              final day = dayById(routine, dayId);
              if (day == null) {
                return const Center(
                  child: Text('Este día no está disponible.'),
                );
              }
              return MobilePage(
                children: [
                  Text(day.name, style: theme.textTheme.headlineMedium),
                  const SizedBox(height: 4),
                  Text(
                    '${day.items.length} ejercicios · Día ${day.index}',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _WarmUpTip(),
                  const SizedBox(height: 20),
                  for (final item in day.items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: TrainingExerciseTile(
                        name: item.name,
                        subtitle:
                            '${item.sets} series · ${item.reps} reps · ${item.restSeconds} s',
                        visual: ExerciseVisualResolver.forMetadata(
                          name: item.name,
                          zone: item.zone,
                          equipment: item.equipment,
                          pattern: item.pattern,
                          libraryId: item.libraryId,
                          sourceId: item.sourceId,
                        ),
                        onTap: () => context.push(
                          Uri(
                            path: '/rutinas/ejercicio/$dayId',
                            queryParameters: {'eid': item.exerciseId},
                          ).toString(),
                        ),
                      ),
                    ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => context.push('/rutinas/sesion/$dayId'),
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: const Text('Comenzar o retomar sesión'),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
    );
  }
}

class _WarmUpTip extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MobileFeaturePanel(
      calm: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.tips_and_updates_outlined,
            size: 20,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Calienta con movimientos suaves. Respeta tu recuperación y detente ante dolor.',
              style: theme.textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

class RecentTrainingSessionsScreen extends StatelessWidget {
  const RecentTrainingSessionsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Sesiones recientes')),
    body: const MobilePage(children: [WorkoutHistoryList()]),
  );
}

class RecordsScreen extends ConsumerWidget {
  const RecordsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Mis récords')),
      body: ref
          .watch(recordsProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => Center(
              child: TrainingErrorState(
                error: error,
                onRetry: () => ref.invalidate(recordsProvider),
              ),
            ),
            data: (rows) => MobilePage(
              children: [
                if (rows.isEmpty)
                  const MobileEmptyState(
                    icon: Icons.leaderboard_outlined,
                    title: 'Sin récords aún',
                    detail: 'Tus mejores marcas aparecen al sincronizar las series con peso.',
                  ),
                if (rows.isNotEmpty) ...[
                  MobileFeaturePanel(
                    calm: true,
                    child: Row(
                      children: [
                        const Icon(
                          Icons.emoji_events_rounded,
                          color: Color(0xFFFFD60A),
                          size: 24,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            '${rows.length} ${rows.length == 1 ? 'marca personal' : 'marcas personales'}',
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                for (final row in rows) _RecordCard(row: row),
              ],
            ),
          ),
    );
  }
}

class _RecordCard extends StatelessWidget {
  const _RecordCard({required this.row});
  final Map<String, dynamic> row;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final weight = row['weight_kg'];
    final reps = row['reps'];
    final date = row['achieved_on']?.toString() ?? '';
    final name =
        (row['exercise'] as Map?)?['name']?.toString() ??
        row['exercise_name']?.toString();

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: MobileFeaturePanel(
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: const Color(0xFFFFD60A).withValues(alpha: .15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.military_tech_rounded,
                color: Color(0xFFFFD60A),
                size: 24,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (name != null)
                    Text(name, style: theme.textTheme.titleSmall),
                  Text(
                    '$weight kg · $reps repeticiones',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (date.isNotEmpty)
                    Text(
                      date,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

TrainingDay? dayById(TrainingRoutine? routine, String id) {
  for (final day in routine?.days ?? <TrainingDay>[]) {
    if (day.id == id) return day;
  }
  return null;
}
