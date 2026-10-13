import 'dart:async';

import 'package:flutter/material.dart';

import '../../../design_system/design_system.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/models/training.dart';
import '../../../data/feature_providers.dart';
import 'training_providers.dart';
import 'training_screens.dart';
import 'training_tools.dart';

class WorkoutScreen extends ConsumerStatefulWidget {
  const WorkoutScreen({super.key, required this.dayId, this.exerciseId});
  final String dayId;
  final String? exerciseId;
  @override
  ConsumerState<WorkoutScreen> createState() => _WorkoutScreenState();
}

class _WorkoutScreenState extends ConsumerState<WorkoutScreen> {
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
    final result = await ref.read(trainingRepositoryProvider).saveWorkout(next);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = result.falloOnull?.mensaje;
      if (result.esExito) _workout = next;
    });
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
    ref.watch(workoutSyncProvider);
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Portales Gym')),
      body: ref
          .watch(routineProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => const Center(
              child: Text('No está disponible la rutina guardada.'),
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
              return MobilePage(
                children: [
                  GymHero(
                    title: day.name,
                    eyebrow: 'REGISTRAR ENTRENAMIENTO',
                    image: GymImages.athlete(
                      ref.watch(memberContextProvider).value?.sex,
                    ),
                    description: 'Registra cada serie. Se guarda en tu dispositivo y se sincroniza al recuperar conexión.',
                  ),
                  if (_error != null) Text(_error!),
                  const SizedBox(height: 16),
                  TextButton.icon(
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (_) => const BarbellTool(),
                    ),
                    icon: const Icon(Icons.fitness_center),
                    label: const Text('Calculadora de discos para barra'),
                  ),
                  if (finished) ...[
                    const Text('Sesión terminada y guardada.'),
                    FilledButton(
                      onPressed: _busy
                          ? null
                          : () => _save(
                              WorkoutLog(
                                id: const Uuid().v4(),
                                dayId: day.id,
                                startedAt: ref.read(clockProvider).now(),
                              ),
                            ),
                      child: const Text('Comenzar otra sesión'),
                    ),
                  ] else ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            DropdownButtonFormField<String>(
                              itemHeight: null,
                              initialValue: _selected(day),
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Ejercicio',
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
                            const SizedBox(height: 16),
                            TextField(
                              controller: _weight,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(
                                labelText: 'Peso (kg)',
                                helperText: 'Escribe 0 para ejercicios con tu peso corporal.',
                                helperMaxLines: 3,
                              ),
                            ),
                            const SizedBox(height: 16),
                            TextField(
                              controller: _reps,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Repeticiones',
                              ),
                            ),
                            const SizedBox(height: 24),
                            FilledButton(
                              onPressed: _busy ? null : () => _record(day),
                              child: Text(
                                _busy ? 'Guardando…' : 'Guardar serie',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (remaining > 0)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Text(
                          'Descanso: $remaining segundos',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                      ),
                    const SizedBox(height: 16),
                    if (_workout != null)
                      OutlinedButton(
                        onPressed: _busy
                            ? null
                            : () => _save(
                                _workout!.finish(ref.read(clockProvider).now()),
                              ),
                        child: const Text('Terminar sesión'),
                      ),
                  ],
                  for (final s in _workout?.sets ?? <Map<String, Object?>>[])
                    ListTile(
                      title: Text(
                        day.items
                                .where((i) => i.exerciseId == s['exercise_id'])
                                .firstOrNull
                                ?.name ??
                            'Ejercicio',
                      ),
                      subtitle: Text(
                        'Serie ${s['set_number']} · ${s['reps']} rep · ${s['weight_kg']} kg',
                      ),
                    ),
                  OutlinedButton(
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
                    child: const Text('Comprobar sincronización'),
                  ),
                ],
              );
            },
          ),
    );
  }
}
