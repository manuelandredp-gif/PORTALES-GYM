import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/training.dart';
import '../../../core/models/workout_sync.dart';
import '../progress/progress_overview_providers.dart';
import 'training_providers.dart';

class WorkoutSyncIndicator extends ConsumerWidget {
  const WorkoutSyncIndicator({super.key, this.routine, this.showCheck = false});

  final TrainingRoutine? routine;
  final bool showCheck;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(workoutSyncStatusProvider);
    final pending = status.value ?? const [];
    if (pending.isEmpty && !status.hasError && !showCheck) {
      return const SizedBox.shrink();
    }
    final label = status.hasError
        ? 'Revisar sincronización'
        : switch (pending.length) {
            0 => 'Comprobar sincronización',
            1 => '1 sesión sin sincronizar',
            final count => '$count sesiones sin sincronizar',
          };
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: OutlinedButton.icon(
        onPressed: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          showDragHandle: true,
          useSafeArea: true,
          builder: (_) => _WorkoutSyncDetails(routine: routine),
        ),
        icon: Icon(
          pending.isEmpty && !status.hasError
              ? Icons.sync
              : Icons.cloud_off_outlined,
        ),
        label: Text(label),
      ),
    );
  }
}

class _WorkoutSyncDetails extends ConsumerStatefulWidget {
  const _WorkoutSyncDetails({this.routine});

  final TrainingRoutine? routine;

  @override
  ConsumerState<_WorkoutSyncDetails> createState() =>
      _WorkoutSyncDetailsState();
}

class _WorkoutSyncDetailsState extends ConsumerState<_WorkoutSyncDetails> {
  bool _retrying = false;

  Future<void> _retry() async {
    setState(() => _retrying = true);
    final repository = ref.read(trainingRepositoryProvider);
    await repository.synchronize(retryRejected: true);
    if (!mounted) return;
    if (identical(repository, ref.read(trainingRepositoryProvider))) {
      if (ref.read(workoutSyncStatusProvider).hasError) {
        ref.invalidate(workoutSyncStatusProvider);
      }
      ref.invalidate(workoutHistoryProvider);
      ref.invalidate(workoutSummaryProvider);
      ref.invalidate(recordsProvider);
    }
    setState(() => _retrying = false);
  }

  String _description(PendingWorkoutSync entry) => switch (entry.issue) {
    null => 'En espera de envío.',
    WorkoutSyncIssue.offline =>
      'Sin conexión. Conéctate a internet y reintenta.',
    WorkoutSyncIssue.timeout =>
      'El servidor tardó en responder. Reintenta en unos momentos.',
    WorkoutSyncIssue.signIn => 'Tu sesión de acceso venció. Vuelve a iniciar sesión con la misma cuenta y reintenta.',
    WorkoutSyncIssue.membership =>
      'Tu membresía no está vigente. Podrás reintentar después de renovarla.',
    WorkoutSyncIssue.access => 'El gimnasio no autorizó el envío. Confirma con tu entrenador que la rutina siga asignada y reintenta.',
    WorkoutSyncIssue.invalid => 'El servidor rechazó los datos. Si puedes editar la sesión, revísala antes de reintentar. Si vuelve a fallar, pide ayuda en recepción.',
    WorkoutSyncIssue.closed => 'El servidor ya registró el cierre. Consulta la sesión confirmada en Historial.',
    WorkoutSyncIssue.discarded =>
      'El servidor ya confirmó el abandono de esta sesión.',
    WorkoutSyncIssue.unavailable => 'El servicio de entrenamiento no pudo recibir el envío. Reintenta más tarde.',
  };

  String _title(BuildContext context, PendingWorkoutSync entry) {
    final name = widget.routine?.days
        .where((d) => d.id == entry.dayId)
        .firstOrNull
        ?.name;
    final action = entry.discarding ? 'Abandono de sesión' : 'Entrenamiento';
    final at = entry.startedAt?.toLocal();
    if (at == null) return name ?? action;
    final format = MaterialLocalizations.of(context);
    return '${entry.discarding || name == null ? action : name} · '
        '${format.formatShortDate(at)} · ${format.formatTimeOfDay(TimeOfDay.fromDateTime(at))}';
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(workoutSyncStatusProvider);
    final pending = status.value ?? const [];
    final canRetry =
        status.hasError ||
        pending.any((entry) => entry.issue?.isTerminal != true);
    return FractionallySizedBox(
      heightFactor: .72,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              'Sincronización de entrenamientos',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              children: [
                if (status.hasError)
                  const Text(
                    'No se pudo leer el estado de los envíos en este dispositivo.',
                  )
                else if (status.isLoading && !status.hasValue)
                  const LinearProgressIndicator(
                    semanticsLabel: 'Consultando envíos',
                  )
                else if (pending.isEmpty)
                  const Text('Todo sincronizado.')
                else ...[
                  const Text(
                    'Los envíos siguen guardados en este dispositivo.',
                  ),
                  const SizedBox(height: 8),
                  for (final entry in pending)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        entry.issue == null
                            ? Icons.schedule
                            : Icons.info_outline,
                      ),
                      title: Text(_title(context, entry)),
                      subtitle: Text(_description(entry)),
                    ),
                ],
              ],
            ),
          ),
          if (canRetry || _retrying)
            SafeArea(
              top: false,
              minimum: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: FilledButton.icon(
                onPressed: _retrying ? null : _retry,
                icon: const Icon(Icons.sync),
                label: Text(
                  _retrying ? 'Sincronizando…' : 'Reintentar sincronización',
                ),
              ),
            ),
        ],
      ),
    );
  }
}
