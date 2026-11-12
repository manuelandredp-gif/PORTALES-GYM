class TrainingItem {
  const TrainingItem({
    required this.id,
    required this.exerciseId,
    required this.name,
    required this.sets,
    required this.reps,
    required this.restSeconds,
    required this.instructions,
    this.weight = 0,
    this.zone = '',
    this.sourceId = '',
    this.primaryMuscles = const [],
    this.secondaryMuscles = const [],
  });
  final String id, exerciseId, name, instructions, zone, sourceId;
  final int sets, reps, restSeconds;
  final double weight;
  final List<String> primaryMuscles, secondaryMuscles;
  factory TrainingItem.fromJson(Map<String, dynamic> json) {
    final exercise = json['exercises'] as Map<String, dynamic>;
    return TrainingItem(
      id: json['id'],
      exerciseId: json['exercise_id'],
      name: exercise['name'],
      instructions: exercise['instructions_es'] ?? '',
      sets: (json['sets'] as num?)?.toInt() ?? 2,
      reps: (json['reps'] as num?)?.toInt() ?? 10,
      restSeconds: (json['rest_seconds'] as num?)?.toInt() ?? 90,
      weight: (json['target_weight_kg'] as num?)?.toDouble() ?? 0,
      zone: exercise['zone'] ?? '',
      sourceId: exercise['source_id'] ?? '',
      primaryMuscles: _strings(exercise['primary_muscles']),
      secondaryMuscles: _strings(exercise['secondary_muscles']),
    );
  }
  static List<String> _strings(Object? value) {
    if (value is List) return value.whereType<String>().toList();
    return const [];
  }
}

class TrainingDay {
  const TrainingDay({
    required this.id,
    required this.name,
    required this.index,
    required this.items,
  });
  final String id, name;
  final int index;
  final List<TrainingItem> items;
  factory TrainingDay.fromJson(Map<String, dynamic> json) => TrainingDay(
    id: json['id'],
    name: json['name'],
    index: (json['day_index'] as num).toInt(),
    items: (json['routine_items'] as List)
        .cast<Map<String, dynamic>>()
        .map(TrainingItem.fromJson)
        .toList(),
  );
}

class TrainingRoutine {
  const TrainingRoutine({
    required this.id,
    required this.title,
    required this.source,
    required this.days,
  });
  final String id, title, source;
  final List<TrainingDay> days;
  factory TrainingRoutine.fromJson(Map<String, dynamic> json) =>
      TrainingRoutine(
        id: json['id'],
        title: json['title'],
        source: json['source'],
        days:
            (json['routine_days'] as List)
                .cast<Map<String, dynamic>>()
                .map(TrainingDay.fromJson)
                .toList()
              ..sort((a, b) => a.index.compareTo(b.index)),
      );
}

class WorkoutLog {
  WorkoutLog({
    required this.id,
    required this.dayId,
    required this.startedAt,
    this.finishedAt,
    List<Map<String, Object?>> sets = const [],
  }) : sets = List.unmodifiable(
         sets.map((s) => Map<String, Object?>.unmodifiable(s)),
       );
  final String id, dayId;
  final DateTime startedAt;
  final DateTime? finishedAt;
  final List<Map<String, Object?>> sets;
  WorkoutLog add(Map<String, Object?> set) => WorkoutLog(
    id: id,
    dayId: dayId,
    startedAt: startedAt,
    finishedAt: finishedAt,
    sets: [...sets, set],
  );
  WorkoutLog finish(DateTime at) => WorkoutLog(
    id: id,
    dayId: dayId,
    startedAt: startedAt,
    finishedAt: at,
    sets: sets,
  );
  Map<String, Object?> toJson() => {
    'id': id,
    'routine_day_id': dayId,
    'started_at': startedAt.toUtc().toIso8601String(),
    'finished_at': finishedAt?.toUtc().toIso8601String(),
    'sets': sets,
  };
  factory WorkoutLog.fromJson(Map<String, dynamic> json) => WorkoutLog(
    id: json['id'],
    dayId: json['routine_day_id'],
    startedAt: DateTime.parse(json['started_at']),
    finishedAt: DateTime.tryParse(json['finished_at'] ?? ''),
    sets: (json['sets'] as List)
        .map((s) => Map<String, Object?>.from(s as Map))
        .toList(),
  );
}
