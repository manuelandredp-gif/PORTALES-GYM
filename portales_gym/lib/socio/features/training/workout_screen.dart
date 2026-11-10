import 'dart:async';

import 'package:flutter/material.dart';

import '../../../design_system/design_system.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/models/training.dart';
import '../../../data/feature_providers.dart';
import '../../../data/providers.dart';
import 'training_providers.dart';
import 'training_screens.dart';
import 'training_tools.dart';
import 'training_error_state.dart';
import '../progress/progress_overview_providers.dart';

class WorkoutScreen extends ConsumerWidget {
  const WorkoutScreen({super.key, required this.dayId, this.exerciseId});
  final String dayId;
  final String? exerciseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => _WorkoutContent(
    key: ValueKey((
      ref.watch(identidadSesionProvider).value,
      ref.watch(trainingRepositoryProvider),
    )),
    dayId: dayId,
    exerciseId: exerciseId,
  );
}

/// A new account must never inherit the previous account's editable session.
class _WorkoutContent extends ConsumerStatefulWidget {
  const _WorkoutContent({super.key, required this.dayId, this.exerciseId});
  final String dayId;
  final String? exerciseId;
  @override
  ConsumerState<_WorkoutContent> createState() => _WorkoutScreenState();
}

class _WorkoutScreenState extends ConsumerState<_WorkoutContent> {
  WorkoutLog? _workout;
  bool _busy = false, _loading = true;
  String? _error;
  DateTime? _restUntil;
  Timer? _ticker;
  final _weight = TextEditingController(text: '0'),
      _reps = TextEditingController(text: '10');
  String? _exercise;
  String _selected(TrainingDay day) {
    final requested = _exercise ?? widget.exerciseId;
    return day.items.any((i) => i.exerciseId == requested)
        ? requested!
        : day.items.first.exerciseId;
  }

  @override
  void initState() {
    super.initState();
    unawaited(_load());
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _restUntil != null) {
        setState(() {
          if (!_restUntil!.isAfter(ref.read(clockProvider).now())) {
            _restUntil = null;
          }
        });
      }
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _weight.dispose();
    _reps.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final result = await ref
        .read(trainingRepositoryProvider)
        .loadWorkout(widget.dayId);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _workout = result.valorOnull;
      _error = result.falloOnull?.mensaje;
    });
  }

  Future<void> _save(WorkoutLog next) async {
    if (_busy) return;
    setState(() => _busy = true);
    final repository = ref.read(trainingRepositoryProvider);
    final member = ref.read(memberContextProvider).value;
    final result = await repository.saveWorkout(next);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = result.falloOnull?.mensaje;
      if (result.esExito) _workout = next;
    });
    if (result.esExito && next.finishedAt != null) {
      // saveWorkout persists locally first. Read server totals after its existing
      // synchronization attempt, without delaying local confirmation.
      unawaited(
        repository.synchronize().then((_) {
          if (!mounted ||
              ref.read(memberContextProvider).value?.id != member?.id ||
              ref.read(memberContextProvider).value?.gymId != member?.gymId) {
            return;
          }
          ref.invalidate(workoutSummaryProvider);
          ref.invalidate(workoutHistoryProvider);
        }),
      );
    }
  }

  Future<void> _record(TrainingDay day) async {
    if (_busy) return;
    final weight = double.tryParse(_weight.text.replaceAll(',', '.'));
    final reps = int.tryParse(_reps.text);
    if (weight == null ||
        !weight.isFinite ||
        weight < 0 ||
        weight > 1000 ||
        reps == null ||
        reps < 1 ||
        reps > 100) {
      setState(
        () => _error = 'Revisa el peso (0–1000 kg) y repeticiones (1–100).',
      );
      return;
    }
    final exercise = _selected(day);
    final now = ref.read(clockProvider).now();
    final current =
        _workout ??
        WorkoutLog(id: const Uuid().v4(), dayId: day.id, startedAt: now);
    final number =
        current.sets.where((s) => s['exercise_id'] == exercise).length + 1;
    if (number > 100) {
      setState(
        () => _error = 'Ya registraste el máximo de series por ejercicio.',
      );
      return;
    }
    final next = current.add({
      'id': const Uuid().v4(),
      'exercise_id': exercise,
      'set_number': number,
      'weight_kg': weight,
      'reps': reps,
      'done_at': now.toUtc().toIso8601String(),
    });
    await _save(next);
    if (mounted && _workout == next) {
      final item = day.items.firstWhere((x) => x.exerciseId == exercise);
      setState(() => _restUntil = now.add(Duration(seconds: item.restSeconds)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    ref.watch(workoutSyncProvider);
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Registrar entrenamiento')),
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
              final day = dayById(routine, widget.dayId);
              if (day == null || day.items.isEmpty) {
                return const Center(
                  child: Text('Día sin ejercicios disponibles.'),
                );
              }
              final finished = _workout?.finishedAt != null;
              final remaining =
                  (_restUntil
                              ?.difference(ref.watch(clockProvider).now())
                              .inSeconds ??
                          0)
                      .clamp(0, 600);
              final setCount = _workout?.sets.length ?? 0;

              return MobilePage(
                children: [
                  // -- Session header --
                  MobileFeaturePanel(
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: finished
                                ? const Color(0xFF34C759).withValues(alpha: .15)
                                : theme.colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            finished
                                ? Icons.check_circle_rounded
                                : Icons.fitness_center,
                            color: finished
                                ? const Color(0xFF34C759)
                                : theme.colorScheme.onPrimaryContainer,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                day.name,
                                style: theme.textTheme.titleMedium,
                              ),
                              Text(
                                finished
                                    ? 'Sesión terminada · $setCount series'
                                    : setCount > 0
                                    ? '$setCount ${setCount == 1 ? 'serie registrada' : 'series registradas'}'
                                    : 'Registra cada serie para guardarla.',
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        _error!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.error,
                        ),
                      ),
                    ),

                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => showDialog<void>(
                        context: context,
                        builder: (_) => const BarbellTool(),
                      ),
                      icon: const Icon(Icons.calculate_outlined, size: 18),
                      label: const Text('Calculadora de discos'),
                    ),
                  ),

                  // -- Rest timer --
                  if (remaining > 0) ...[
                    const SizedBox(height: 8),
                    MobileFeaturePanel(
                      child: Row(
                        children: [
                          SizedBox(
                            width: 48,
                            height: 48,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                SizedBox(
                                  width: 44,
                                  height: 44,
                                  child: CircularProgressIndicator(
                                    value: remaining / 120,
                                    strokeWidth: 4,
                                    backgroundColor: theme
                                        .colorScheme
                                        .surfaceContainerHighest,
                                    color: const Color(0xFF007AFF),
                                  ),
                                ),
                                Icon(
                                  Icons.timer,
                                  size: 20,
                                  color: const Color(0xFF007AFF),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 14),
                          Text(
                            'Descanso: $remaining s',
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: const Color(0xFF007AFF),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  if (finished) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _busy
                            ? null
                            : () => _save(
                                WorkoutLog(
                                  id: const Uuid().v4(),
                                  dayId: day.id,
                                  startedAt: ref.read(clockProvider).now(),
                                ),
                              ),
                        icon: const Icon(Icons.replay),
                        label: const Text('Comenzar otra sesión'),
                      ),
                    ),
                  ] else ...[
                    // -- Input card --
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Registrar serie',
                              style: theme.textTheme.titleSmall,
                            ),
                            const SizedBox(height: 14),
                            DropdownButtonFormField<String>(
                              itemHeight: null,
                              initialValue: _selected(day),
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Ejercicio',
                                prefixIcon: Icon(Icons.fitness_center),
                              ),
                              items: day.items
                                  .map(
                                    (i) => DropdownMenuItem(
                                      value: i.exerciseId,
                                      child: Text(i.name),
                                    ),
                                  )
                                  .toList(),
                              onChanged: _busy
                                  ? null
                                  : (value) =>
                                        setState(() => _exercise = value),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _weight,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    decoration: const InputDecoration(
                                      labelText: 'Peso (kg)',
                                      prefixIcon: Icon(
                                        Icons.monitor_weight_outlined,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: TextField(
                                    controller: _reps,
                                    keyboardType: TextInputType.number,
                                    decoration: const InputDecoration(
                                      labelText: 'Repeticiones',
                                      prefixIcon: Icon(Icons.repeat),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            FilledButton.icon(
                              onPressed: _busy ? null : () => _record(day),
                              icon: Icon(
                                _busy ? Icons.hourglass_top : Icons.add,
                              ),
                              label: Text(
                                _busy ? 'Guardando…' : 'Guardar serie',
                              ),
                              style: FilledButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (_workout != null)
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _busy
                              ? null
                              : () => _save(
                                  _workout!.finish(
                                    ref.read(clockProvider).now(),
                                  ),
                                ),
                          icon: const Icon(Icons.check),
                          label: const Text('Terminar sesión'),
                        ),
                      ),
                  ],

                  // -- Logged sets --
                  if ((_workout?.sets ?? []).isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Text(
                      'Series registradas',
                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: 8),
                    for (final s in _workout!.sets.reversed)
                      Card(
                        margin: const EdgeInsets.only(bottom: 6),
                        child: ListTile(
                          leading: CircleAvatar(
                            radius: 18,
                            backgroundColor: theme.colorScheme.primaryContainer,
                            child: Text(
                              '${s['set_number']}',
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: theme.colorScheme.onPrimaryContainer,
                              ),
                            ),
                          ),
                          title: Text(
                            day.items
                                    .where(
                                      (i) => i.exerciseId == s['exercise_id'],
                                    )
                                    .firstOrNull
                                    ?.name ??
                                'Ejercicio',
                          ),
                          subtitle: Text(
                            '${s['weight_kg']} kg · ${s['reps']} rep',
                          ),
                        ),
                      ),
                  ],

                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: _busy
                        ? null
                        : () async {
                            await ref
                                .read(trainingRepositoryProvider)
                                .synchronize();
                            final count = await ref
                                .read(trainingRepositoryProvider)
                                .pendingCount();
                            if (mounted) {
                              setState(
                                () => _error = count == 0
                                    ? 'Todo sincronizado.'
                                    : '$count sesiones pendientes; se conservan en tu dispositivo.',
                              );
                            }
                          },
                    icon: const Icon(Icons.sync),
                    label: const Text('Comprobar sincronización'),
                  ),
                ],
              );
            },
          ),
    );
  }
}
