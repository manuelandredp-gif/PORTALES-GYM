import '../../features/machines/machine_animation.dart';
import '../../features/machines/machine_guide_catalog.dart';
import '../../../core/models/training.dart';

class ExerciseMachineLink {
  const ExerciseMachineLink({
    required this.machineCode,
    required this.machineName,
    required this.renderThumbnail,
    required this.photoAsset,
    this.exerciseSlug,
    this.animation,
    this.provisional = false,
  });
  final String machineCode, machineName, renderThumbnail;
  final String photoAsset;
  final String? exerciseSlug;
  final MachineAnimation? animation;
  final bool provisional;
  String? get videoAsset =>
      exerciseSlug == null ? null : MachineMediaAssets.byExercise[exerciseSlug];
}

/// Maps exercise names to confirmed PORTALES machines using explicit machine-name aliases.
///
/// Returns `null` for unrecognized exercises or ambiguous names (free-weight,
/// cable, band variants). A doubtful match is always `null`.
abstract final class ExerciseMachineLinker {
  static const _freeWeightIndicators = [
    'mancuerna',
    'mancuernas',
    'dumbbell',
    'dumbbells',
    'barra',
    'barbell',
    'cable',
    'cables',
    'polea',
    'poleas',
    'banda',
    'bandas',
    'elástica',
    'elásticas',
    'libre',
    'free weight',
    'kettlebell',
    'pesa rusa',
    'trx',
    'suspensión',
    'smith',
  ];

  // Exact, normalized machine names only. A muscle or generic movement does
  // not identify its equipment (e.g. a biceps curl can use free weights).
  static const _names = <String, List<String>>{
    'pectoral-fly': [
      'aperturas de pecho en maquina',
      'apertura de pecho en maquina',
      'aperturas pectorales en maquina',
      'pectoral fly machine',
      'pec deck',
      'peck deck',
    ],
    'reverse-fly': [
      'aperturas inversas en maquina',
      'apertura inversa en maquina',
      'deltoides posterior en maquina',
      'reverse fly machine',
      'rear deltoid machine',
      'reverse pec deck',
    ],
    'shoulder-press': [
      'press de hombros en maquina',
      'press de hombro en maquina',
      'press militar en maquina',
      'shoulder press machine',
    ],
    'hip-abduction': [
      'abduccion de cadera en maquina',
      'abductores en maquina',
      'hip abduction machine',
    ],
    'hip-adduction': [
      'aduccion de cadera en maquina',
      'aductores en maquina',
      'hip adduction machine',
    ],
    'biceps-curl': [
      'curl de biceps en maquina',
      'curl biceps en maquina',
      'biceps curl machine',
      'curl predicador en maquina',
    ],
  };

  static String _normalize(String value) {
    var text = value.toLowerCase().trim();
    const accents = {
      'á': 'a',
      'é': 'e',
      'í': 'i',
      'ó': 'o',
      'ú': 'u',
      'ü': 'u',
    };
    for (final entry in accents.entries) {
      text = text.replaceAll(entry.key, entry.value);
    }
    return text.replaceAll(RegExp(r'\s+'), ' ');
  }

  static const _slugToCode = <String, String>{
    'pectoral-fly': 'PORTALES-001',
    'reverse-fly': 'PORTALES-001',
    'shoulder-press': 'PORTALES-003',
    'hip-abduction': 'PORTALES-005',
    'hip-adduction': 'PORTALES-005',
    'biceps-curl': 'PORTALES-006',
  };

  static ExerciseMachineLink? link(TrainingItem item) {
    final lower = item.name.toLowerCase();

    for (final indicator in _freeWeightIndicators) {
      if (lower.contains(indicator)) return null;
    }

    final normalized = _normalize(item.name);
    for (final entry in _names.entries) {
      if (!entry.value.contains(normalized)) continue;
      final slug = entry.key;
      final code = _slugToCode[slug]!;
      final catalog = MachineGuideCatalog.byCode(code);
      if (catalog == null) continue;
      final animation = MachineAnimationCatalog.byCode[code]
          ?.where((a) => a.file == slug)
          .firstOrNull;
      return ExerciseMachineLink(
        machineCode: code,
        machineName: catalog.name,
        renderThumbnail: catalog.thumbnail,
        photoAsset: 'assets/images/machines/$code-photo.webp',
        exerciseSlug: slug,
        animation: animation,
        provisional: catalog.provisional,
      );
    }
    return null;
  }
}
