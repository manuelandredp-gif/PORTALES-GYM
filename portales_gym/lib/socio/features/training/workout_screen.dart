import 'rest_countdown.dart';
import 'workout_effort_field.dart';
import '../../../core/domain/services/workout_set_entry.dart';

import 'dart:async';

import 'package:flutter/material.dart';

import '../../../design_system/design_system.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/errors/failure.dart';
import '../../../core/errors/result.dart';
import '../../../core/models/training.dart';
import '../../../core/domain/services/progressive_overload_service.dart';
import '../../../data/feature_providers.dart';
import '../../../data/providers.dart';
import 'training_providers.dart';
import 'training_screens.dart';
import 'training_tools.dart';
import 'training_error_state.dart';
import 'workout_set_edit_dialog.dart';
import 'workout_sync_indicator.dart';
import '../progress/progress_overview_providers.dart';

class WorkoutScreen extends ConsumerWidget {
  const WorkoutScreen({
    super.key,
    required this.dayId,
    this.exerciseId,
    this.startOnOpen = false,
  });
  final String dayId;
  final String? exerciseId;
  final bool startOnOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) => _WorkoutContent(
    key: ValueKey((
      ref.watch(identidadSesionProvider).value,
      ref.watch(trainingRepositoryProvider),
      dayId,
      exerciseId,
      startOnOpen,
    )),
    dayId: dayId,
    exerciseId: exerciseId,
    startOnOpen: startOnOpen,
  );
}

/// A new account must never inherit the previous account's editable session.
class _WorkoutContent extends ConsumerStatefulWidget {
  const _WorkoutContent({
    super.key,
    required this.dayId,
    this.exerciseId,
    required this.startOnOpen,
  });
  final String dayId;
  final String? exerciseId;
  final bool startOnOpen;
  @override
  ConsumerState<_WorkoutContent> createState() => _WorkoutScreenState();
}

class _WorkoutScreenState extends ConsumerState<_WorkoutContent> {
  WorkoutLog? _workout;
  bool _busy = false, _loading = true, _loadFailed = false;
  String? _error;
  List<String> _sessionRecommendations = const [];
  DateTime? _restUntil;
  int _restSeconds = 0;
  final _weight = TextEditingController(text: '0');
  String? _repsText;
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
    // Precarga el último peso usado en vez de "0" cuando llega el historial.
    ref.listenManual(workoutHistoryProvider, (_, next) {
      final day = dayById(ref.read(routineProvider).value, widget.dayId);
      if (next.hasValue && _weight.text == '0' && day != null) {
        if (day.items.isNotEmpty) _prefillWeight(_selected(day));
      }
    }, fireImmediately: true);
  }

  ({double kg, int reps})? _lastSet(String exerciseId) =>
      ProgressiveOverloadService.lastSet(
        exerciseId,
        _workout?.sets ?? const [],
        ref.read(workoutHistoryProvider).value ?? const [],
      );

  static String _kg(double kg) => kg.toString().replaceAll(RegExp(r'\.0$'), '');

  void _prefillWeight(String exerciseId) {
    final last = _lastSet(exerciseId);
    _weight.text = last == null ? '0' : _kg(last.kg);
  }

  @override
  void dispose() {
    _weight.dispose();
    _sessionNotes.dispose();
    _adjustmentReason.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final day = widget.startOnOpen
        ? dayById(
            (await AsyncValue.guard(() => ref.read(routineProvider.future)))
                .value,
            widget.dayId,
          )
        : null;
    if (!mounted) return;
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

    if (!result.esExito || day == null || day.items.isEmpty) return;
    final finished = _workout?.finishedAt;
    final timezone =
        ref.read(memberContextProvider).value?.gymTimezone ?? 'America/Lima';
    final completedToday =
        finished != null &&
        DateUtils.isSameDay(
          gymDateAt(finished, timezone: timezone),
          gymToday(ref.read(clockProvider), timezone: timezone),
        );
    if (_workout == null || (finished != null && !completedToday)) {
      await _start(day);
    }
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
    if (result.esExito) ref.invalidate(workoutForDayProvider(next.dayId));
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
    final exercise = _selected(day);
    final item = day.items.firstWhere((i) => i.exerciseId == exercise);
    final parsed = WorkoutSetEntry.parse(
      weightText: _weight.text,
      repsText: _repsText ?? item.reps.toString(),
      effort: _rpe,
    );
    if (!parsed.esExito) {
      setState(() => _error = parsed.falloOnull!.mensaje);
      return;
    }
    final entry = parsed.valorOnull!;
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
      setState(() {
        _restSeconds = item.restSeconds;
        _restUntil = now.add(Duration(seconds: item.restSeconds));
      });
    }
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
    final history = ref.read(workoutHistoryProvider).value ?? const [];
    final recommendations = <String>[
      for (final item in day.items)
        if (ProgressiveOverloadService.next(
              item: item,
              current: finished,
              history: history,
            )
            case final next?)
          next.lower
              ? '${item.name}: baja a ${_kg(next.kg)} kg en la próxima sesión; te faltaron repeticiones dos veces seguidas.'
              : '${item.name}: prueba ${_kg(next.kg)} kg en la próxima sesión.',
    ];
    await _save(finished, alreadyBusy: true);
    if (mounted && _workout?.finishedAt != null) {
      setState(() => _sessionRecommendations = recommendations);
    }
  }

  Future<void> _start(TrainingDay day) async {
    if (_busy) return;
    setState(() {
      _sessionRecommendations = const [];
      _repsText = null;
      _prefillWeight(_selected(day));
      _rpe = 'Justo';
      _isWarmup = false;
    });
    await _save(
      WorkoutLog(
        id: const Uuid().v4(),
        dayId: day.id,
        startedAt: ref.read(clockProvider).now(),
      ),
    );
  }

  Future<bool> _confirm(String title, String body, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(action),
            ),
          ],
        ),
      ) ==
      true;

  /// Aplica [change] sobre la sesión guardada más reciente (otra pantalla pudo
  /// agregarle series) y la guarda.
  Future<void> _change(
    Result<WorkoutLog> Function(WorkoutLog current) change,
  ) async {
    if (_busy || _loadFailed) return;
    setState(() => _busy = true);
    final loaded = await ref
        .read(trainingRepositoryProvider)
        .loadWorkout(widget.dayId);
    if (!mounted) return;
    final current = loaded.valorOnull;
    final next = current == null ? null : change(current);
    if (next == null || !next.esExito) {
      setState(() {
        _busy = false;
        if (current != null) _workout = current;
        _error =
            next?.falloOnull?.mensaje ??
            loaded.falloOnull?.mensaje ??
            'No se pudo recuperar tu sesión.';
      });
      return;
    }
    await _save(next.valorOnull!, alreadyBusy: true);
  }

  Future<void> _editSet(Map<String, Object?> set) async {
    final edit = await showDialog<WorkoutSetEdit>(
      context: context,
      builder: (_) => WorkoutSetEditDialog(set: set),
    );
    if (edit == null || !mounted) return;
    final parsed = WorkoutSetEntry.parse(
      weightText: edit.weight,
      repsText: edit.reps,
      effort: edit.effort,
    );
    if (!parsed.esExito) {
      setState(() => _error = parsed.falloOnull!.mensaje);
      return;
    }
    await _change(
      (current) =>
          parsed.valorOnull!.replace(workout: current, setId: '${set['id']}'),
    );
  }

  Future<void> _deleteSet(Map<String, Object?> set) async {
    if (!await _confirm(
          '¿Borrar esta serie?',
          'Se quitará de tu sesión.',
          'Borrar',
        ) ||
        !mounted) {
      return;
    }
    await _change(
      (current) => current.finishedAt != null
          ? const Fallo(DatosInvalidos('Esta sesión ya terminó.'))
          : Exito(current.removeSet('${set['id']}')),
    );
  }

  Future<void> _abandon() async {
    final workout = _workout;
    if (workout == null || workout.finishedAt != null || _busy) return;
    final count = workout.sets.length;
    if (!await _confirm(
          '¿Abandonar la sesión?',
          count == 0
              ? 'No se guardará esta sesión.'
              : 'Se borrarán ${count == 1 ? 'la serie registrada' : 'las $count series registradas'}. No se puede deshacer.',
          'Abandonar',
        ) ||
        !mounted ||
        _busy ||
        !identical(_workout, workout)) {
      return;
    }
    setState(() => _busy = true);
    final result = await ref
        .read(trainingRepositoryProvider)
        .discardWorkout(workout);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = result.falloOnull?.mensaje;
      if (result.esExito) {
        _workout = null;
        _restUntil = null;
      }
    });
    if (!result.esExito) return;
    ref.invalidate(workoutForDayProvider(workout.dayId));
    await Navigator.of(context).maybePop();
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
              final syncStatus = ref.watch(workoutSyncStatusProvider);
              final pending = syncStatus.value
                  ?.where((entry) => entry.id == _workout?.id)
                  .firstOrNull;
              final showSyncNotice =
                  syncStatus.hasError || syncStatus.value?.isNotEmpty == true;
              final conflict = pending?.issue?.isTerminal == true;
              final finished = _workout?.finishedAt != null;
              final readOnly = finished || conflict;

              ref.watch(workoutHistoryProvider);
              final last = _lastSet(_selected(day));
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
                                    ? '${pending == null && syncStatus.hasValue ? 'Sesión terminada' : 'Sesión terminada en este dispositivo'} · $setCount series'
                                    : conflict
                                    ? 'Copia guardada en este dispositivo'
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

                  if (showSyncNotice) ...[
                    const SizedBox(height: 8),
                    WorkoutSyncIndicator(routine: routine),
                  ],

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

                  if (_restUntil != null && !readOnly)
                    RestCountdown(
                      until: _restUntil!,
                      durationSeconds: _restSeconds,
                    ),

                  if (readOnly) ...[
                    if (!conflict && _sessionRecommendations.isNotEmpty) ...[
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
                                  : (value) => setState(() {
                                      if (value == _selected(day)) return;
                                      _exercise = value;
                                      _repsText = null;
                                      if (value != null) _prefillWeight(value);
                                      _rpe = 'Justo';
                                      _isWarmup = false;
                                    }),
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
                                    decoration: InputDecoration(
                                      labelText: 'Peso (kg)',
                                      helperText: last == null
                                          ? null
                                          : 'Última vez: ${_kg(last.kg)} kg × ${last.reps}',
                                      prefixIcon: const Icon(
                                        Icons.monitor_weight_outlined,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: TextFormField(
                                    key: ValueKey((
                                      _selected(day),
                                      _workout?.finishedAt,
                                    )),
                                    initialValue: day.items
                                        .firstWhere(
                                          (item) =>
                                              item.exerciseId == _selected(day),
                                        )
                                        .reps
                                        .toString(),
                                    onChanged: (text) => _repsText = text,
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
                              TextButton.icon(
                                onPressed: _busy ? null : _abandon,
                                icon: const Icon(Icons.delete_outline),
                                label: const Text('Abandonar sesión'),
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
                          trailing: readOnly
                              ? null
                              : PopupMenuButton<bool>(
                                  tooltip: 'Opciones de la serie',
                                  enabled: !_busy,
                                  onSelected: (edit) =>
                                      edit ? _editSet(s) : _deleteSet(s),
                                  itemBuilder: (_) => const [
                                    PopupMenuItem(
                                      value: true,
                                      child: Text('Corregir'),
                                    ),
                                    PopupMenuItem(
                                      value: false,
                                      child: Text('Borrar'),
                                    ),
                                  ],
                                ),
                        ),
                      ),
                  ],
                  if (!showSyncNotice) ...[
                    const SizedBox(height: 16),
                    WorkoutSyncIndicator(routine: routine, showCheck: true),
                  ],
                ],
              );
            },
          ),
    );
  }
}
