import 'rest_countdown.dart';
import 'workout_effort_field.dart';
import '../../../core/domain/services/workout_set_entry.dart';

import 'dart:async';

import 'package:flutter/material.dart';

import '../../../design_system/design_system.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/models/training.dart';
import '../../../core/domain/services/progressive_overload_service.dart';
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
  bool _busy = false, _loading = true, _loadFailed = false;
  String? _error;
  String? _progressionMessage;
  List<String> _sessionRecommendations = const [];
  DateTime? _restUntil;
  int _restSeconds = 0;
  final _weight = TextEditingController(text: '0'),
      _reps = TextEditingController(text: '10');
  final _sessionNotes = TextEditingController();
  final _adjustmentReason = TextEditingController();
  String? _exercise;
  String _rpe = 'Justo';
  String _sessionEffort = 'Justo';
  bool _isWarmup = false;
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
  }

  @override
  void dispose() {
    _weight.dispose();
    _reps.dispose();
    _sessionNotes.dispose();
    _adjustmentReason.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await ref
        .read(trainingRepositoryProvider)
        .loadWorkout(widget.dayId);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _loadFailed = !result.esExito;
      if (result.esExito) _workout = result.valorOnull;
      _error = result.falloOnull?.mensaje;
    });
  }

  Future<void> _save(WorkoutLog next, {bool alreadyBusy = false}) async {
    if (_busy && !alreadyBusy) return;
    setState(() => _busy = true);
    final repository = ref.read(trainingRepositoryProvider);
    final member = ref.read(memberContextProvider).value;
    final result = await repository.saveWorkout(next);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = result.falloOnull?.mensaje;
      if (result.esExito) {
        _workout = next;
        if (next.finishedAt != null || next.sets.isEmpty) _restUntil = null;
      }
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
    if (_busy || _loading || _loadFailed) return;
    final parsed = WorkoutSetEntry.parse(
      weightText: _weight.text,
      repsText: _reps.text,
      effort: _rpe,
    );
    if (!parsed.esExito) {
      setState(() => _error = parsed.falloOnull!.mensaje);
      return;
    }
    final entry = parsed.valorOnull!;
    final exercise = _selected(day);
    setState(() => _busy = true);
    final loaded = await ref
        .read(trainingRepositoryProvider)
        .loadWorkout(widget.dayId);
    if (!mounted) return;
    if (!loaded.esExito) {
      setState(() {
        _busy = false;
        _loadFailed = true;
        _error = loaded.falloOnull?.mensaje;
      });
      return;
    }
    final now = ref.read(clockProvider).now();
    final current =
        loaded.valorOnull ??
        WorkoutLog(id: const Uuid().v4(), dayId: day.id, startedAt: now);
    if (current.finishedAt != null) {
      setState(() {
        _workout = current;
        _busy = false;
        _restUntil = null;
      });
      return;
    }
    final appended = entry.append(
      workout: current,
      exerciseId: exercise,
      setId: const Uuid().v4(),
      at: now,
      isWorkSet: !_isWarmup,
    );
    if (!appended.esExito) {
      setState(() {
        _busy = false;
        _error = appended.falloOnull!.mensaje;
      });
      return;
    }
    final next = appended.valorOnull!;
    await _save(next, alreadyBusy: true);
    if (mounted && _workout == next) {
      final item = day.items.firstWhere((x) => x.exerciseId == exercise);
      final completed = next.sets
          .where(
            (set) =>
                set['exercise_id'] == exercise && set['set_kind'] != 'warmup',
          )
          .map(
            (set) => SerieRegistrada(
              done: true,
              rpe: set['rpe'] is String ? set['rpe'] as String : null,
            ),
          )
          .toList();
      setState(() {
        _restSeconds = item.restSeconds;
        _restUntil = now.add(Duration(seconds: item.restSeconds));
        _progressionMessage =
            !_isWarmup && entry.weight > 0 && completed.length >= item.sets
            ? ProgressiveOverloadService.evaluateProgression(
                currentKg: entry.weight,
                sets: completed,
              ).recommendationText
            : null;
      });
    }
  }

  List<String> _recommendations(TrainingDay day, WorkoutLog workout) {
    final messages = <String>[];
    for (final item in day.items) {
      final sets = workout.sets
          .where(
            (set) =>
                set['exercise_id'] == item.exerciseId &&
                set['set_kind'] != 'warmup',
          )
          .toList();
      if (sets.length < item.sets) continue;
      final currentKg = double.tryParse(sets.last['weight_kg'].toString()) ?? 0;
      if (currentKg <= 0) continue;
      final result = ProgressiveOverloadService.evaluateProgression(
        currentKg: currentKg,
        sets: [
          for (final set in sets)
            SerieRegistrada(
              done: true,
              rpe: set['rpe'] is String ? set['rpe'] as String : null,
            ),
        ],
      );
      if (result.recommendationText.isNotEmpty) {
        messages.add('${item.name}: ${result.recommendationText}');
      }
    }
    return List.unmodifiable(messages);
  }

  Future<void> _finish(TrainingDay day) async {
    if (_busy || _loadFailed) return;
    setState(() => _busy = true);
    final loaded = await ref
        .read(trainingRepositoryProvider)
        .loadWorkout(widget.dayId);
    if (!mounted) return;
    if (!loaded.esExito || loaded.valorOnull == null) {
      setState(() {
        _busy = false;
        _loadFailed = true;
        _error =
            loaded.falloOnull?.mensaje ??
            'No se pudo recuperar tu sesión. Reintenta antes de terminar.';
      });
      return;
    }
    final current = loaded.valorOnull!;
    if (current.finishedAt != null) {
      setState(() {
        _workout = current;
        _busy = false;
        _restUntil = null;
      });
      return;
    }
    final finished = current
        .withReflection(
          sessionEffort: _sessionEffort,
          notes: _sessionNotes.text.trim(),
          adjustmentReason: _adjustmentReason.text.trim(),
        )
        .finish(ref.read(clockProvider).now());
    final recommendations = _recommendations(day, finished);
    await _save(finished, alreadyBusy: true);
    if (mounted && _workout?.finishedAt != null) {
      setState(() => _sessionRecommendations = recommendations);
    }
  }

  Future<void> _start(TrainingDay day) async {
    if (_busy) return;
    setState(() => _sessionRecommendations = const []);
    await _save(
      WorkoutLog(
        id: const Uuid().v4(),
        dayId: day.id,
        startedAt: ref.read(clockProvider).now(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    ref.watch(workoutSyncProvider);
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_loadFailed) {
      return Scaffold(
        appBar: AppBar(title: const Text('Registrar entrenamiento')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off_outlined, size: 36),
                const SizedBox(height: 16),
                Text(_error ?? 'No se pudo cargar tu sesión.'),
                const SizedBox(height: 16),
                FilledButton(onPressed: _load, child: const Text('Reintentar')),
              ],
            ),
          ),
        ),
      );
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
                  if (_progressionMessage != null) ...[
                    const SizedBox(height: 12),
                    MobileFeaturePanel(
                      calm: true,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.trending_up_outlined),
                          const SizedBox(width: 12),
                          Expanded(child: Text(_progressionMessage!)),
                        ],
                      ),
                    ),
                  ],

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

                  if (_restUntil != null && !finished)
                    RestCountdown(
                      until: _restUntil!,
                      durationSeconds: _restSeconds,
                    ),

                  if (finished) ...[
                    if (_sessionRecommendations.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      MobileFeaturePanel(
                        calm: true,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.insights_outlined),
                                const SizedBox(width: 10),
                                Text(
                                  'Para tu próxima sesión',
                                  style: theme.textTheme.titleSmall,
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            for (final message in _sessionRecommendations)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Text(message),
                              ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _busy ? null : () => _start(day),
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
                            const SizedBox(height: 14),
                            WorkoutEffortField(
                              key: const ValueKey('workout-set-effort'),
                              value: _rpe,
                              onChanged: _busy
                                  ? null
                                  : (value) => setState(() => _rpe = value),
                            ),
                            const SizedBox(height: 6),
                            SwitchListTile.adaptive(
                              contentPadding: EdgeInsets.zero,
                              value: _isWarmup,
                              onChanged: _busy
                                  ? null
                                  : (value) =>
                                        setState(() => _isWarmup = value),
                              title: const Text('Serie de aproximación'),
                              subtitle: const Text(
                                'Se guarda, pero no cuenta como trabajo efectivo ni cambia tus recomendaciones.',
                              ),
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
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                'Cierre de sesión',
                                style: theme.textTheme.titleSmall,
                              ),
                              const Text(
                                'Opcional. Registra cómo te fue; no modifica tu plan ni prescribe una carga.',
                              ),
                              const SizedBox(height: 12),
                              OutlinedButton.icon(
                                onPressed: _busy ? null : () => _finish(day),
                                icon: const Icon(Icons.check),
                                label: const Text('Terminar sesión'),
                              ),
                              const SizedBox(height: 8),
                              WorkoutEffortField(
                                key: const ValueKey('workout-session-effort'),
                                value: _sessionEffort,
                                onChanged: _busy
                                    ? null
                                    : (value) => setState(
                                        () => _sessionEffort = value,
                                      ),
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: _adjustmentReason,
                                maxLength: 500,
                                maxLines: 2,
                                enabled: !_busy,
                                decoration: const InputDecoration(
                                  labelText: 'Motivo de ajuste (opcional)',
                                ),
                              ),
                              TextField(
                                controller: _sessionNotes,
                                maxLength: 1000,
                                maxLines: 3,
                                enabled: !_busy,
                                decoration: const InputDecoration(
                                  labelText: 'Notas de sesión (opcional)',
                                ),
                              ),
                            ],
                          ),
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
                            '${s['set_kind'] == 'warmup' ? 'Aproximación · ' : ''}${s['weight_kg']} kg · ${s['reps']} rep · ${s['rpe'] ?? 'Esfuerzo no registrado'}',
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
