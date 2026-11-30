import 'rest_countdown.dart';
import 'workout_effort_field.dart';
import '../../../core/domain/services/workout_set_entry.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/models/training.dart';
import '../../../data/feature_providers.dart';
import '../../../data/providers.dart';
import '../../../design_system/design_system.dart';
import '../machines/machine_animation.dart';
import '../machines/machine_usage_guide.dart';
import 'exercise_machine_linker.dart';
import 'exercise_visuals.dart';
import 'training_providers.dart';
import 'training_screens.dart';
import 'training_error_state.dart';
import 'mvp_example_catalog.dart';

import 'package:go_router/go_router.dart';

class ExerciseDetailScreen extends ConsumerWidget {
  const ExerciseDetailScreen({
    super.key,
    required this.dayId,
    required this.exerciseId,
  });
  final String dayId;
  final String exerciseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _ExerciseDetailContent(
      key: ValueKey((
        ref.watch(identidadSesionProvider).value,
        ref.watch(trainingRepositoryProvider),
        dayId,
        exerciseId,
      )),
      dayId: dayId,
      exerciseId: exerciseId,
    );
  }
}

class _ExerciseDetailContent extends ConsumerStatefulWidget {
  const _ExerciseDetailContent({
    super.key,
    required this.dayId,
    required this.exerciseId,
  });
  final String dayId;
  final String exerciseId;
  @override
  ConsumerState<_ExerciseDetailContent> createState() =>
      _ExerciseDetailContentState();
}

class _ExerciseDetailContentState
    extends ConsumerState<_ExerciseDetailContent> {
  WorkoutLog? _workout;
  bool _busy = false, _loading = true, _loadFailed = false;
  String? _error;
  DateTime? _restUntil;
  int _restSeconds = 0;
  final _weight = TextEditingController(text: '0');
  String? _repsText;
  String _rpe = 'Justo';
  bool _isWarmup = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _weight.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _loadFailed = false;
    });
    final result = await ref
        .read(trainingRepositoryProvider)
        .loadWorkout(widget.dayId);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (result.esExito) {
        _workout = result.valorOnull;
        _loadFailed = false;
      } else {
        _loadFailed = true;
        _error = result.falloOnull?.mensaje;
      }
    });
  }

  Future<void> _startNew() {
    setState(() {
      _repsText = null;
      _weight.text = '0';
      _rpe = 'Justo';
      _isWarmup = false;
    });
    return _save(
      WorkoutLog(
        id: const Uuid().v4(),
        dayId: widget.dayId,
        startedAt: ref.read(clockProvider).now(),
      ),
    );
  }

  Future<void> _save(WorkoutLog next) async {
    final result = await ref.read(trainingRepositoryProvider).saveWorkout(next);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = result.falloOnull?.mensaje;
      if (result.esExito) _workout = next;
    });
    if (result.esExito) ref.invalidate(workoutForDayProvider(next.dayId));
  }

  Future<void> _record(TrainingItem item) async {
    if (_busy || _loading || _loadFailed) return;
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
    // Re-read before every append: another exercise screen can have saved
    // sets while this route was underneath it in the navigation stack.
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
        WorkoutLog(id: const Uuid().v4(), dayId: widget.dayId, startedAt: now);
    if (current.finishedAt != null) {
      setState(() {
        _workout = current;
        _busy = false;
      });
      return;
    }
    final appended = entry.append(
      workout: current,
      exerciseId: widget.exerciseId,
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
    await _save(next);
    if (mounted && _workout == next) {
      setState(() {
        _restSeconds = item.restSeconds;
        _restUntil = now.add(Duration(seconds: item.restSeconds));
      });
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
              if (day == null) {
                return const Center(
                  child: Text('Este día no está disponible.'),
                );
              }
              final item = day.items
                  .where((i) => i.exerciseId == widget.exerciseId)
                  .firstOrNull;
              if (item == null) {
                return const Center(child: Text('Ejercicio no encontrado.'));
              }

              final link = ExerciseMachineLinker.link(item);
              final visual = ExerciseVisualResolver.forItem(item);
              final hasMachinePhoto = visual.isVerifiedMachinePhoto;
              final canRecord = !_loadFailed;
              final guide = link?.exerciseSlug != null
                  ? MachineUsageGuide.byExercise[link!.exerciseSlug]
                  : null;
              final animation = link?.animation;

              final muscles = <String>[
                ...item.primaryMuscles,
                if (animation != null && item.primaryMuscles.isEmpty)
                  animation.primaryMuscles,
              ];
              final secondaryMuscles = <String>[
                ...item.secondaryMuscles,
                if (animation != null && item.secondaryMuscles.isEmpty)
                  animation.secondaryMuscles,
              ];

              final mySets = (_workout?.sets ?? [])
                  .where((s) => s['exercise_id'] == widget.exerciseId)
                  .toList();
              final finished = _workout?.finishedAt != null;

              return CustomScrollView(
                slivers: [
                  SliverAppBar(
                    expandedHeight: 300,
                    pinned: true,
                    flexibleSpace: FlexibleSpaceBar(
                      background: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.asset(
                            visual.asset,
                            fit: BoxFit.cover,
                            excludeFromSemantics: true,
                            cacheWidth: 720,
                          ),
                          DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.black.withValues(alpha: .7),
                                  Colors.transparent,
                                  Colors.black.withValues(alpha: .82),
                                ],
                                stops: const [0, .4, 1],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    title: Text(
                      item.name,
                      style: const TextStyle(fontSize: 16),
                    ),
                  ),
                  SliverPadding(
                    padding: EdgeInsets.all(MobileStyle.of(context).pageInset),
                    sliver: SliverList.list(
                      children: [
                        ...[
                          Text(item.name, style: theme.textTheme.headlineSmall),
                          const SizedBox(height: 8),
                        ],

                        // Sets/reps/weight summary
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            _DetailChip(
                              icon: Icons.repeat,
                              label: '${item.sets} × ${item.reps}',
                            ),
                            _DetailChip(
                              icon: Icons.timer_outlined,
                              label: '${item.restSeconds}s descanso',
                            ),
                            if (item.weight > 0)
                              _DetailChip(
                                icon: Icons.fitness_center,
                                label:
                                    '${item.weight.toStringAsFixed(item.weight == item.weight.roundToDouble() ? 0 : 1)} kg',
                              ),
                            if (item.weight == 0 &&
                                item.equipment.isNotEmpty &&
                                item.equipment != 'peso_corporal')
                              const _DetailChip(
                                icon: Icons.tune,
                                label: 'Carga por ajustar',
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Muscles
                        if (muscles.isNotEmpty || secondaryMuscles.isNotEmpty)
                          MobileFeaturePanel(
                            calm: true,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (muscles.isNotEmpty) ...[
                                  Text(
                                    'Músculos principales',
                                    style: theme.textTheme.labelMedium
                                        ?.copyWith(
                                          color: theme.colorScheme.primary,
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    children: [
                                      for (final m in muscles)
                                        _MuscleChip(label: m, primary: true),
                                    ],
                                  ),
                                ],
                                if (secondaryMuscles.isNotEmpty) ...[
                                  const SizedBox(height: 10),
                                  Text(
                                    'También trabaja',
                                    style: theme.textTheme.labelMedium
                                        ?.copyWith(
                                          color: theme
                                              .colorScheme
                                              .onSurfaceVariant,
                                        ),
                                  ),
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    children: [
                                      for (final m in secondaryMuscles)
                                        _MuscleChip(label: m, primary: false),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                        const SizedBox(height: 16),
                        if (item.notes.isNotEmpty) ...[
                          MobileFeaturePanel(child: Text(item.notes)),
                          const SizedBox(height: 12),
                        ],
                        if (MvpExampleCatalog.byId(item.libraryId) != null) ...[
                          OutlinedButton.icon(
                            onPressed: () =>
                                context.push('/ejercicios/${item.libraryId}'),
                            icon: const Icon(Icons.menu_book_outlined),
                            label: const Text('Ver guía del ejercicio'),
                          ),
                          const SizedBox(height: 12),
                        ],

                        // Video demonstration
                        if (link?.videoAsset != null) ...[
                          Text(
                            'Demostración',
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Equipo equivalente · animación 3D',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 8),
                          MachineVideo(
                            key: ValueKey(link!.videoAsset),
                            url: link.videoAsset!,
                          ),
                          const SizedBox(height: 16),
                        ],

                        // Instructions
                        if (item.instructions.isNotEmpty) ...[
                          Text(
                            'Instrucciones',
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            item.instructions,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],

                        // Usage guide from machine catalog
                        if (guide != null) ...[
                          Text(
                            'Guía de uso',
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 8),
                          for (final section in [
                            ('Prepara la máquina', guide.setup),
                            ('Colócate', guide.posture),
                            ('Haz el movimiento', guide.movement),
                            ('Errores a evitar', guide.mistakes),
                          ]) ...[
                            _GuideSection(
                              title: section.$1,
                              content: section.$2,
                            ),
                            const SizedBox(height: 8),
                          ],
                          const SizedBox(height: 8),
                        ],

                        if (_restUntil != null && !finished)
                          RestCountdown(
                            until: _restUntil!,
                            durationSeconds: _restSeconds,
                          ),

                        // Set logging
                        if (_loadFailed) ...[
                          const Divider(height: 32),
                          MobileFeaturePanel(
                            calm: true,
                            child: Column(
                              children: [
                                Icon(
                                  Icons.cloud_off,
                                  color: theme.colorScheme.error,
                                  size: 28,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  _error ?? 'No se pudo cargar la sesión.',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.error,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 12),
                                FilledButton.tonalIcon(
                                  onPressed: _loading ? null : _load,
                                  icon: const Icon(Icons.refresh),
                                  label: const Text('Reintentar'),
                                ),
                              ],
                            ),
                          ),
                        ] else if (!finished && canRecord) ...[
                          const Divider(height: 32),
                          Text(
                            'Registrar serie',
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 12),
                          if (_error != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Text(
                                _error!,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.error,
                                ),
                              ),
                            ),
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
                                child: TextFormField(
                                  key: ValueKey((
                                    item.exerciseId,
                                    _workout?.finishedAt,
                                  )),
                                  initialValue: item.reps.toString(),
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
                            key: const ValueKey('exercise-set-effort'),
                            value: _rpe,
                            onChanged: _busy
                                ? null
                                : (value) => setState(() => _rpe = value),
                          ),
                          SwitchListTile.adaptive(
                            contentPadding: EdgeInsets.zero,
                            value: _isWarmup,
                            onChanged: _busy
                                ? null
                                : (value) => setState(() => _isWarmup = value),
                            title: const Text('Serie de aproximación'),
                            subtitle: const Text(
                              'No cuenta como serie efectiva ni cambia recomendaciones.',
                            ),
                          ),
                          const SizedBox(height: 14),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              onPressed: _busy ? null : () => _record(item),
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
                          ),
                        ] else ...[
                          MobileFeaturePanel(
                            calm: true,
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.check_circle_rounded,
                                  color: Color(0xFF34C759),
                                  size: 22,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Sesión terminada',
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // La sesión guardada puede ser de otro día: permite
                          // empezar una nueva, como en la pantalla de sesión.
                          if (canRecord) ...[
                            const SizedBox(height: 12),
                            FilledButton.icon(
                              onPressed: _busy ? null : _startNew,
                              icon: const Icon(Icons.replay),
                              label: const Text('Comenzar otra sesión'),
                            ),
                          ],
                        ],

                        // Logged sets for this exercise
                        if (mySets.isNotEmpty) ...[
                          const SizedBox(height: 20),
                          Text(
                            'Series de este ejercicio',
                            style: theme.textTheme.titleSmall,
                          ),
                          const SizedBox(height: 8),
                          for (final s in mySets.reversed) _SetRow(set: s),
                        ],

                        if (hasMachinePhoto && link != null) ...[
                          const SizedBox(height: 16),
                          Text(
                            link.machineName,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
    );
  }
}

class _DetailChip extends StatelessWidget {
  const _DetailChip({required this.icon, required this.label});
  final IconData icon;
  final String label;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: .5),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 4),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _MuscleChip extends StatelessWidget {
  const _MuscleChip({required this.label, required this.primary});
  final String label;
  final bool primary;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: primary
            ? theme.colorScheme.primary.withValues(alpha: .12)
            : theme.colorScheme.surfaceContainerHighest.withValues(alpha: .5),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: primary
              ? theme.colorScheme.primary
              : theme.colorScheme.onSurfaceVariant,
          fontWeight: primary ? FontWeight.w600 : FontWeight.w500,
        ),
      ),
    );
  }
}

class _GuideSection extends StatelessWidget {
  const _GuideSection({required this.title, required this.content});
  final String title, content;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MobileFeaturePanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            content,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _SetRow extends StatelessWidget {
  const _SetRow({required this.set});
  final Map<String, Object?> set;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: MobileFeaturePanel(
        child: Row(
          children: [
            CircleAvatar(
              radius: 16,
              backgroundColor: theme.colorScheme.primaryContainer,
              child: Text(
                '${set['set_number']}',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onPrimaryContainer,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                '${set['set_kind'] == 'warmup' ? 'Aproximación · ' : ''}${set['weight_kg']} kg · ${set['reps']} rep · ${set['rpe'] ?? 'Esfuerzo sin registrar'}',
                style: theme.textTheme.bodyMedium,
              ),
            ),
            Icon(Icons.check, size: 18, color: const Color(0xFF34C759)),
          ],
        ),
      ),
    );
  }
}
