import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/training.dart';
import '../../../core/models/training_catalog_exercise.dart';
import '../../../shared/privacy/privacy_screen.dart';
import '../machines/machine_animation.dart';
import 'exercise_library_index.dart';
import 'mvp_example_catalog.dart';
import 'training_catalog_provider.dart';
import 'training_providers.dart';

class ExerciseReferenceScreen extends ConsumerWidget {
  const ExerciseReferenceScreen({super.key, required this.exerciseId});
  final String exerciseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final exercise = MvpExampleCatalog.byId(exerciseId);
    final catalog = ref.watch(trainingCatalogProvider);
    final entry = ExerciseLibraryIndex(catalog: catalog.value ?? const [])
        .entries
        .where((entry) => entry.id == exerciseId)
        .firstOrNull;
    if (entry == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Guía del ejercicio')),
        body: Center(
          child: catalog.isLoading
              ? const CircularProgressIndicator()
              : catalog.hasError
              ? TextButton.icon(
                  onPressed: () => ref.invalidate(trainingCatalogProvider),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Reintentar catálogo del gimnasio'),
                )
              : const Text('Ejercicio no encontrado.'),
        ),
      );
    }
    final visual = entry.visual;
    return Scaffold(
      appBar: AppBar(title: const Text('Guía del ejercicio')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(entry.name, style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 8),
            Text(
              [entry.zone, entry.equipment, exerciseSkillLabels[entry.skill]]
                  .whereType<String>()
                  .where((value) => value.isNotEmpty)
                  .join(' · '),
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Image.asset(
                visual.asset,
                height: 188,
                width: double.infinity,
                fit: BoxFit.contain,
                semanticLabel: visual.semanticLabel,
              ),
            ),
            if (entry.exercise case final catalogExercise?)
              _ExerciseRoutineAction(exercise: catalogExercise),
            const SizedBox(height: 12),
            if (exercise?.id == 'machine-shoulder-press') ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Image.asset(
                  'assets/images/machines/PORTALES-003-photo.webp',
                  height: 260,
                  fit: BoxFit.contain,
                  cacheWidth: 720,
                  semanticLabel:
                      'Press de hombros fotografiado en Portales Gym',
                ),
              ),
              const SizedBox(height: 12),
              const MachineDemonstration(machineCode: 'PORTALES-003'),
            ],
            if (entry.mainMuscle.isNotEmpty)
              _ReferenceSection(
                icon: Icons.accessibility_new,
                title: 'Músculos que trabaja',
                text:
                    exercise?.muscles ??
                    (entry.exercise!.primaryMuscles.isEmpty
                        ? entry.zone
                        : entry.exercise!.primaryMuscles.join(' · ')),
              ),
            if (exercise != null) ...[
              _ReferenceSection(
                icon: Icons.tune,
                title: '1 · Prepara el equipo',
                text: exercise.setup,
              ),
              _ReferenceSection(
                icon: Icons.repeat,
                title: '2 · Realiza el movimiento',
                text: exercise.movement,
              ),
              _ReferenceSection(
                icon: Icons.fact_check_outlined,
                title: '3 · Cuida la técnica',
                text: exercise.avoid,
              ),
              if (exercise.id != 'machine-shoulder-press')
                const _ReferenceSection(
                  icon: Icons.ondemand_video_outlined,
                  title: 'Demostración pendiente',
                  text: 'Aún no hay un video verificado para esta variante. Consulta el movimiento con tu entrenador.',
                ),
              const SizedBox(height: 12),
              const Text(
                'La carga, las series y el recorrido se ajustan a tu plan y a tu equipo. Detente si aparece dolor y consulta al entrenador.',
              ),
              const SizedBox(height: 12),
              _ReferenceSourceButton(exercise: exercise),
            ] else
              _ReferenceSection(
                icon: Icons.fact_check_outlined,
                title: 'Instrucciones y técnica',
                text: entry.exercise!.instructions.isEmpty
                    ? 'Consulta la técnica con tu entrenador.'
                    : entry.exercise!.instructions,
              ),
          ],
        ),
      ),
    );
  }
}

class _ExerciseRoutineAction extends ConsumerStatefulWidget {
  const _ExerciseRoutineAction({required this.exercise});

  final TrainingCatalogExercise exercise;

  @override
  ConsumerState<_ExerciseRoutineAction> createState() =>
      _ExerciseRoutineActionState();
}

class _ExerciseRoutineActionState
    extends ConsumerState<_ExerciseRoutineAction> {
  bool _saving = false;

  Future<void> _add(List<TrainingDay> days) async {
    final repository = ref.read(trainingCatalogRepositoryProvider);
    if (repository == null || _saving) return;
    setState(() => _saving = true);
    try {
      final day = await showModalBottomSheet<TrainingDay>(
        context: context,
        showDragHandle: true,
        useSafeArea: true,
        isScrollControlled: true,
        builder: (sheet) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              Text(
                'Agregar a un día',
                style: Theme.of(sheet).textTheme.titleLarge,
              ),
              for (final day in days)
                ListTile(
                  leading: const Icon(Icons.calendar_month_outlined),
                  title: Text(day.name),
                  subtitle: Text('Día ${day.index}'),
                  onTap: () => Navigator.of(sheet).pop(day),
                ),
            ],
          ),
        ),
      );
      if (day == null || !mounted) return;
      final result = await repository.addRoutineExercise(
        dayId: day.id,
        exerciseId: widget.exercise.id,
      );
      if (!mounted) return;
      if (result.esExito) ref.invalidate(routineProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.falloOnull?.mensaje ?? 'Ejercicio agregado a ${day.name}.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(routineProvider);
    final routine = state.value;
    final exercise = widget.exercise;
    final assigned = [
      for (final day in routine?.days ?? const <TrainingDay>[])
        if (day.items.any((item) => item.exerciseId == exercise.id)) day,
    ];
    final available = (routine?.days ?? const <TrainingDay>[])
        .where((day) => !assigned.contains(day))
        .toList();
    if (routine == null && (state.isLoading || state.hasError)) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 10),
        if (exercise.canAdd &&
            routine != null &&
            routine.source != 'coach' &&
            available.isNotEmpty)
          FilledButton.icon(
            icon: const Icon(Icons.add_rounded),
            onPressed: _saving ? null : () => _add(available),
            label: Text(_saving ? 'Agregando…' : 'Agregar a mi rutina'),
          )
        else if (assigned.isEmpty)
          Text(
            !exercise.canAdd
                ? 'Disponible para consulta'
                : routine?.source == 'coach'
                ? 'Tu entrenador puede editar la rutina asignada.'
                : 'Prepara una rutina para agregar ejercicios.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        for (final day in assigned)
          OutlinedButton.icon(
            onPressed: () => context.push(
              Uri(
                path: '/rutinas/ejercicio/${day.id}',
                queryParameters: {'eid': exercise.id},
              ).toString(),
            ),
            icon: const Icon(Icons.fitness_center_outlined),
            label: Text('Ver en ${day.name} · Día ${day.index}'),
          ),
      ],
    );
  }
}

class _ReferenceSection extends StatelessWidget {
  const _ReferenceSection({
    required this.icon,
    required this.title,
    required this.text,
  });
  final IconData icon;
  final String title, text;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.symmetric(vertical: 6),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 8),
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(text),
        ],
      ),
    ),
  );
}

class _ReferenceSourceButton extends ConsumerWidget {
  const _ReferenceSourceButton({required this.exercise});
  final MvpExerciseExample exercise;

  @override
  Widget build(BuildContext context, WidgetRef ref) => OutlinedButton.icon(
    icon: const Icon(Icons.open_in_new),
    label: const Text('Fuente técnica · StrengthLog (inglés)'),
    onPressed: () async {
      var opened = false;
      try {
        opened = await ref.read(externalDocumentOpenerProvider)(
          exercise.source,
        );
      } catch (_) {
        // A failed platform launch is recoverable; retain the offline guide.
      }
      if (!context.mounted || opened) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No se pudo abrir la fuente. La guía sigue disponible sin conexión.',
          ),
        ),
      );
    },
  );
}
