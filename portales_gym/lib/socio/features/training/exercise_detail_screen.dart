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
import 'training_providers.dart';
import 'training_screens.dart';
import 'training_error_state.dart';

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
  Timer? _ticker;
  final _weight = TextEditingController(text: '0');
  final _reps = TextEditingController(text: '10');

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

  Future<void> _save(WorkoutLog next) async {
    final result = await ref.read(trainingRepositoryProvider).saveWorkout(next);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = result.falloOnull?.mensaje;
      if (result.esExito) _workout = next;
    });
  }

  Future<void> _record(TrainingItem item) async {
    if (_busy || _loading || _loadFailed) return;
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
    final number =
        current.sets
            .where((s) => s['exercise_id'] == widget.exerciseId)
            .length +
        1;
    if (number > 100) {
      setState(() {
        _error = 'Ya registraste el máximo de series por ejercicio.';
        _busy = false;
      });
      return;
    }
    final next = current.add({
      'id': const Uuid().v4(),
      'exercise_id': widget.exerciseId,
      'set_number': number,
      'weight_kg': weight,
      'reps': reps,
      'done_at': now.toUtc().toIso8601String(),
    });
    await _save(next);
    if (mounted && _workout == next) {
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
              final hasPhoto = link != null && !link.provisional;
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

              final remaining =
                  (_restUntil
                              ?.difference(ref.watch(clockProvider).now())
                              .inSeconds ??
                          0)
                      .clamp(0, 600);

              return CustomScrollView(
                slivers: [
                  SliverAppBar(
                    expandedHeight: hasPhoto ? 300 : 0,
                    pinned: true,
                    flexibleSpace: hasPhoto
                        ? FlexibleSpaceBar(
                            background: Stack(
                              fit: StackFit.expand,
                              children: [
                                Image.asset(
                                  link.photoAsset,
                                  fit: BoxFit.contain,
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
                          )
                        : null,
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

                        // Rest timer
                        if (remaining > 0) ...[
                          _RestTimer(remaining: remaining),
                          const SizedBox(height: 12),
                        ],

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
                        ] else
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

                        if (hasPhoto) ...[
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

class _RestTimer extends StatelessWidget {
  const _RestTimer({required this.remaining});
  final int remaining;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MobileFeaturePanel(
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
                    backgroundColor: theme.colorScheme.surfaceContainerHighest,
                    color: const Color(0xFF007AFF),
                  ),
                ),
                const Icon(Icons.timer, size: 20, color: Color(0xFF007AFF)),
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
                '${set['weight_kg']} kg · ${set['reps']} rep',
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
