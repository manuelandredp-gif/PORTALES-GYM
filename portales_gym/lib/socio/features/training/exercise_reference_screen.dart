import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/privacy/privacy_screen.dart';
import '../machines/machine_animation.dart';
import 'mvp_example_catalog.dart';
import 'exercise_visuals.dart';

class ExerciseReferenceScreen extends StatelessWidget {
  const ExerciseReferenceScreen({super.key, required this.exerciseId});
  final String exerciseId;

  @override
  Widget build(BuildContext context) {
    final exercise = MvpExampleCatalog.byId(exerciseId);
    final visual = exercise == null
        ? null
        : ExerciseVisualResolver.forMetadata(
            name: exercise.name,
            zone: exercise.zone,
            equipment: exercise.equipment,
            libraryId: exercise.id,
          );
    return Scaffold(
      appBar: AppBar(title: const Text('Guía del ejercicio')),
      body: exercise == null
          ? const Center(child: Text('Ejercicio no encontrado.'))
          : SafeArea(
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Text(
                    exercise.name,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 8),
                  Text('${exercise.zone} · ${exercise.equipment}'),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: Image.asset(
                      visual!.asset,
                      height: 220,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      semanticLabel: visual.semanticLabel,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (exercise.id == 'machine-shoulder-press') ...[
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
                  _ReferenceSection(
                    icon: Icons.accessibility_new,
                    title: 'Músculos que trabaja',
                    text: exercise.muscles,
                  ),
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
                ],
              ),
            ),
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
