import 'package:flutter/material.dart';

import '../../../core/models/training.dart';
import 'exercise_machine_linker.dart';

String normalizeExerciseText(String value) {
  var normalized = value.trim().toLowerCase();
  for (final (accent, plain) in const [
    ('á', 'a'),
    ('é', 'e'),
    ('í', 'i'),
    ('ó', 'o'),
    ('ú', 'u'),
    ('ü', 'u'),
  ]) {
    normalized = normalized.replaceAll(accent, plain);
  }
  return normalized.replaceAll(RegExp(r'\s+'), ' ');
}

String exerciseZoneLabel(String zone) => switch (normalizeExerciseText(zone)) {
  'pecho' => 'Pecho',
  'espalda' => 'Espalda',
  'hombros' || 'hombro' => 'Hombros',
  'brazos' || 'brazo' => 'Brazos',
  'piernas' || 'pierna' => 'Piernas',
  'core' || 'abdomen' => 'Core',
  'cardio' => 'Cardio',
  'cuerpo_completo' || 'full_body' => 'Cuerpo completo',
  _ => zone.trim(),
};

String exerciseEquipmentLabel(String equipment) {
  final value = normalizeExerciseText(equipment);
  if (value.contains('mancuerna')) return 'Mancuernas';
  if (value.contains('polea') || value == 'cable') return 'Polea';
  if (value.contains('barra')) return 'Barra';
  if (value.contains('maquina')) return 'Máquina';
  if (value.contains('banda')) return 'Bandas';
  if (value == 'peso_corporal' || value.contains('peso corporal')) {
    return 'Peso corporal';
  }
  return equipment.trim().replaceAll('_', ' ');
}

String? exercisePrimaryMuscle(List<String> muscles) =>
    muscles.firstOrNull?.split(RegExp(r'[,;.]')).first.trim();

class ExerciseVisual {
  const ExerciseVisual({
    required this.asset,
    required this.semanticLabel,
    this.isVerifiedMachinePhoto = false,
    this.anatomical = false,
  });

  final String asset;
  final String semanticLabel;
  final bool isVerifiedMachinePhoto, anatomical;
}

abstract final class ExerciseVisualResolver {
  static ExerciseVisual forItem(
    TrainingItem item, {
    bool preferDemonstration = false,
  }) {
    final visual = forMetadata(
      name: item.name,
      zone: item.zone,
      pattern: item.pattern,
      equipment: item.equipment,
      libraryId: item.libraryId,
      sourceId: item.sourceId,
    );
    if (preferDemonstration && !visual.anatomical) return visual;
    final machine = ExerciseMachineLinker.link(item);
    if (machine != null && !machine.provisional) {
      return ExerciseVisual(
        asset: machine.photoAsset,
        semanticLabel: 'Foto de ${machine.machineName} en Portales Gym',
        isVerifiedMachinePhoto: true,
      );
    }
    return visual;
  }

  static const _demonstrations = {
    'bench-press',
    'machine-chest-press',
    'incline-bench-press',
    'push-up',
    'lat-pulldown-with-pronated-grip',
    'cable-close-grip-seated-row',
    'dumbbell-row',
    'dumbbell-lateral-raise',
    'dumbbell-shoulder-press',
    'leg-press',
    'squat',
    'goblet-squat',
    'leg-extension',
    'seated-leg-curl',
    'romanian-deadlift',
    'hip-thrust',
    'calf-raise-in-leg-press',
    'standing-calf-raise',
    'dumbbell-curl',
    'hammer-curl',
    'tricep-pushdown-with-rope',
    'cable-crunch',
    'plank',
    'hanging-leg-raise',
    'dumbbell-bench-press',
    'bodyweight-squat',
    'reverse-fly',
    'biceps-curl',
    'pectoral-fly',
    'hip-abduction',
    'hip-adduction',
    'shoulder-press',
  };

  static const _exactNames = {
    'press de banca con barra': 'bench-press',
    'press de pecho con mancuernas': 'dumbbell-bench-press',
    'remo sentado con cable': 'cable-close-grip-seated-row',
    'jalon al pecho': 'lat-pulldown-with-pronated-grip',
    'curl de biceps con mancuernas': 'dumbbell-curl',
    'crunch en polea': 'cable-crunch',
    'prensa de piernas': 'leg-press',
    'sentadilla goblet': 'goblet-squat',
    'aperturas de pecho en maquina': 'pectoral-fly',
    'aperturas inversas en maquina': 'reverse-fly',
    'press de hombros en maquina': 'shoulder-press',
    'abduccion de cadera en maquina': 'hip-abduction',
    'aduccion de cadera en maquina': 'hip-adduction',
    'curl de biceps en maquina': 'biceps-curl',
    'sentadilla sin peso': 'bodyweight-squat',
  };

  static ExerciseVisual forMetadata({
    required String name,
    required String zone,
    required String equipment,
    String pattern = '',
    String libraryId = '',
    String sourceId = '',
  }) {
    final normalizedName = normalizeExerciseText(name);
    final sourceSlug = sourceId.startsWith('pg-training-v1:')
        ? sourceId.split(':').last
        : null;
    final slug = switch (libraryId) {
      'machine-shoulder-press' => 'shoulder-press',
      _ when _demonstrations.contains(libraryId) => libraryId,
      _ => _exactNames[normalizedName] ?? sourceSlug,
    };
    if (_demonstrations.contains(slug)) {
      return ExerciseVisual(
        asset: 'assets/images/exercises/$slug.webp',
        semanticLabel: 'Ilustración de $name',
      );
    }

    final group = exerciseZoneLabel(zone);
    final anatomicalArt = switch (group) {
      'Pecho' => 'training-push',
      'Espalda' => 'training-pull',
      'Piernas' => 'training-legs',
      'Hombros' || 'Brazos' => 'training-upper',
      'Core' => 'training-core',
      'Cuerpo completo' => 'training-full',
      _
          when normalizedName.contains('sentadilla') ||
              normalizedName.contains('gluteo') ||
              normalizedName.contains('gemelo') ||
              normalizedName.contains('prensa') =>
        'training-legs',
      _ when pattern.startsWith('pull') || normalizedName.contains('remo') =>
        'training-pull',
      _ when pattern == 'core' || normalizedName.contains('abdominal') =>
        'training-core',
      _ when pattern == 'push' || normalizedName.contains('press de banca') =>
        'training-push',
      _ => 'training-upper',
    };
    return ExerciseVisual(
      asset: 'assets/images/$anatomicalArt.webp',
      semanticLabel: group.isEmpty
          ? 'Ilustración anatómica'
          : 'Zona muscular: $group',
      anatomical: true,
    );
  }
}

class TrainingPanel extends StatelessWidget {
  const TrainingPanel({
    super.key,
    required this.child,
    this.onTap,
    this.active = false,
    this.radius = 14,
  });

  final Widget child;
  final VoidCallback? onTap;
  final bool active;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
        side: BorderSide(
          color: active ? colors.primary : colors.outlineVariant,
        ),
      ),
      child: onTap == null ? child : InkWell(onTap: onTap, child: child),
    );
  }
}

class TrainingExerciseTile extends StatelessWidget {
  const TrainingExerciseTile({
    super.key,
    required this.name,
    required this.subtitle,
    required this.visual,
    required this.onTap,
    this.trailing = const Icon(Icons.chevron_right_rounded, size: 19),
  });

  final String name, subtitle;
  final ExerciseVisual visual;
  final VoidCallback onTap;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final narrow = MediaQuery.sizeOf(context).width < 345;
    return TrainingPanel(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(7, 5, 10, 5),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: ColoredBox(
                color: theme.colorScheme.surfaceContainerLow,
                child: Image.asset(
                  visual.asset,
                  width: narrow ? 60 : 71,
                  height: 50,
                  cacheWidth: 220,
                  fit: visual.anatomical ? BoxFit.contain : BoxFit.cover,
                  excludeFromSemantics: true,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: theme.textTheme.titleSmall?.copyWith(height: 1.2),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: theme.textTheme.bodySmall?.copyWith(height: 1.2),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            IconTheme(
              data: IconThemeData(color: theme.colorScheme.onSurfaceVariant),
              child: trailing,
            ),
          ],
        ),
      ),
    );
  }
}
