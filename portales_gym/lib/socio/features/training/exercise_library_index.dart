import '../../../core/models/training_catalog_exercise.dart';
import 'exercise_visuals.dart';
import 'mvp_example_catalog.dart';

class ExerciseLibraryEntry {
  const ExerciseLibraryEntry({this.exercise, this.reference});

  final TrainingCatalogExercise? exercise;
  final MvpExerciseExample? reference;

  String get id => reference?.id ?? exercise!.id;
  String get name => exercise?.name ?? reference!.name;
  String get zone => exerciseZoneLabel(exercise?.zone ?? reference!.zone);
  String get equipment =>
      exerciseEquipmentLabel(exercise?.equipment ?? reference!.equipment);
  String get mainMuscle =>
      exercisePrimaryMuscle(exercise?.primaryMuscles ?? [reference!.muscles])
          .nonEmptyOr(zone);
  int? get skill => exercise?.skill ?? exampleSkill(id);

  ExerciseVisual get visual => ExerciseVisualResolver.forMetadata(
    name: name,
    zone: zone,
    equipment: equipment,
    libraryId: reference?.id ?? exercise?.libraryId ?? '',
    sourceId: exercise?.sourceId ?? '',
  );

  String get searchTerms => normalizeExerciseText(
    [
      name,
      exercise?.alternateName ?? '',
      reference?.sourceName ?? '',
      zone,
      equipment,
      mainMuscle,
      ...?exercise?.primaryMuscles,
      reference?.muscles ?? '',
    ].join(' '),
  );

  // Matches the difficulty published by the personalized catalog seed.
  static int? exampleSkill(String id) => switch (id) {
    'bench-press' ||
    'incline-bench-press' ||
    'squat' ||
    'romanian-deadlift' ||
    'hanging-leg-raise' => 3,
    'push-up' ||
    'assisted-pull-up' ||
    'dumbbell-shoulder-press' ||
    'hip-thrust' ||
    'calf-raise-in-leg-press' => 2,
    _ when MvpExampleCatalog.byId(id) != null => 1,
    _ => null,
  };
}

extension on String? {
  String nonEmptyOr(String fallback) =>
      this?.isNotEmpty == true ? this! : fallback;
}

class ExerciseLibraryIndex {
  ExerciseLibraryIndex({
    List<TrainingCatalogExercise> catalog = const [],
    List<MvpExerciseExample> references = MvpExampleCatalog.exercises,
  }) : entries = _merge(catalog, references);

  final List<ExerciseLibraryEntry> entries;

  static List<ExerciseLibraryEntry> _merge(
    List<TrainingCatalogExercise> catalog,
    List<MvpExerciseExample> references,
  ) {
    final byReference = <String, TrainingCatalogExercise>{};
    final ids = references.map((e) => e.id).toSet();
    final extras = <ExerciseLibraryEntry>[];
    for (final exercise in catalog) {
      final libraryId = exercise.libraryId;
      if (ids.contains(libraryId)) {
        final previous = byReference[libraryId];
        if (previous == null || (!previous.canAdd && exercise.canAdd)) {
          byReference[libraryId] = exercise;
        }
      } else {
        extras.add(ExerciseLibraryEntry(exercise: exercise));
      }
    }
    return [
      for (final reference in references)
        ExerciseLibraryEntry(
          reference: reference,
          exercise: byReference[reference.id],
        ),
      ...extras,
    ];
  }

  late final _indexed = [
    for (final entry in entries) (entry, entry.searchTerms),
  ];

  List<ExerciseLibraryEntry> search(
    String query, {
    String? zone,
    String? equipment,
    int? skill,
  }) {
    final words = normalizeExerciseText(query)
        .split(' ')
        .where((s) => s.isNotEmpty);
    return [
      for (final (entry, terms) in _indexed)
        if ((zone == null || entry.zone == zone) &&
            (equipment == null || entry.equipment == equipment) &&
            (skill == null || (entry.skill ?? 0) == skill) &&
            words.every(terms.contains))
          entry,
    ];
  }
}

const exerciseSkillLabels = {
  0: 'Sin clasificar',
  1: 'Principiante',
  2: 'Intermedio',
  3: 'Avanzado',
};
