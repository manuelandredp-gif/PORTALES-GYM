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
    this.weightIncrementKg,
    this.zone = '',
    this.sourceId = '',
    this.equipment = '',
    this.pattern = '',
    this.libraryId = '',
    this.notes = '',
    this.primaryMuscles = const [],
    this.secondaryMuscles = const [],
  });
  final String id, exerciseId, name, instructions, zone, sourceId;
  final String equipment, pattern, libraryId, notes;
  final int sets, reps, restSeconds;
  final double weight;
  final double? weightIncrementKg;
  final List<String> primaryMuscles, secondaryMuscles;
  factory TrainingItem.fromJson(Map<String, dynamic> json) {
    final exercise = json['exercises'] as Map<String, dynamic>;
    final metadata = exercise['training_metadata'];
    final increment = metadata is Map ? metadata['weight_increment_kg'] : null;
    return TrainingItem(
      id: json['id'],
      exerciseId: json['exercise_id'],
      name: exercise['name'],
      instructions: exercise['instructions_es'] ?? '',
      sets: (json['sets'] as num?)?.toInt() ?? 2,
      reps: (json['reps'] as num?)?.toInt() ?? 10,
      restSeconds: (json['rest_seconds'] as num?)?.toInt() ?? 90,
      weightIncrementKg: increment is num ? increment.toDouble() : null,
      weight: (json['target_weight_kg'] as num?)?.toDouble() ?? 0,
      zone: exercise['zone'] ?? '',
      sourceId: exercise['source_id'] ?? '',
      equipment: exercise['equipment'] as String? ?? '',
      pattern: _metadataString(exercise['training_metadata'], 'pattern'),
      libraryId: exercise['training_metadata'] is Map
          ? (exercise['training_metadata'] as Map)['library_id'] as String? ??
                ''
          : '',
      notes: json['notes'] as String? ?? '',
      primaryMuscles: _strings(exercise['primary_muscles']),
      secondaryMuscles: _strings(exercise['secondary_muscles']),
    );
  }
  static List<String> _strings(Object? value) {
    if (value is List) return value.whereType<String>().toList();
    return const [];
  }

  static String _metadataString(Object? metadata, String key) =>
      metadata is Map && metadata[key] is String ? metadata[key] as String : '';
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
    this.goal = '',
    this.prescriptionSummary = '',
    this.equipmentChanged = false,
  });
  final String id, title, source, goal;
  final String prescriptionSummary;
  final bool equipmentChanged;
  final List<TrainingDay> days;
  factory TrainingRoutine.fromJson(Map<String, dynamic> json) =>
      TrainingRoutine(
        id: json['id'],
        title: json['title'],
        source: json['source'],
        goal: json['goal'] as String? ?? '',
        equipmentChanged: json['equipment_changed'] == true,
        prescriptionSummary: json['prescription_context'] is Map
            ? (json['prescription_context'] as Map)['summary'] as String? ?? ''
            : '',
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
    this.sessionEffort,
    this.notes = '',
    this.adjustmentReason = '',
    List<Map<String, Object?>> sets = const [],
  }) : sets = List.unmodifiable(
         sets.map((s) => Map<String, Object?>.unmodifiable(s)),
       );
  final String id, dayId;
  final DateTime startedAt;
  final DateTime? finishedAt;

  /// Optional reflection on the whole session. It is not a clinical metric.
  final String? sessionEffort;
  final String notes;
  final String adjustmentReason;
  final List<Map<String, Object?>> sets;
  WorkoutLog add(Map<String, Object?> set) => WorkoutLog(
    id: id,
    dayId: dayId,
    startedAt: startedAt,
    finishedAt: finishedAt,
    sessionEffort: sessionEffort,
    notes: notes,
    adjustmentReason: adjustmentReason,
    sets: [...sets, set],
  );
  WorkoutLog _withSets(List<Map<String, Object?>> next) => WorkoutLog(
    id: id,
    dayId: dayId,
    startedAt: startedAt,
    finishedAt: finishedAt,
    sessionEffort: sessionEffort,
    notes: notes,
    adjustmentReason: adjustmentReason,
    sets: next,
  );

  /// Corrige una serie conservando su id, ejercicio, número y hora.
  WorkoutLog replaceSet(String setId, Map<String, Object?> changes) =>
      _withSets([
        for (final s in sets) s['id'] == setId ? {...s, ...changes} : s,
      ]);

  /// Borra una serie y renumera las de su ejercicio (1, 2, 3…).
  WorkoutLog removeSet(String setId) {
    final counts = <Object?, int>{};
    return _withSets([
      for (final s in sets)
        if (s['id'] != setId)
          {
            ...s,
            'set_number': counts.update(
              s['exercise_id'],
              (n) => n + 1,
              ifAbsent: () => 1,
            ),
          },
    ]);
  }

  WorkoutLog withReflection({
    String? sessionEffort,
    String? notes,
    String? adjustmentReason,
  }) => WorkoutLog(
    id: id,
    dayId: dayId,
    startedAt: startedAt,
    finishedAt: finishedAt,
    sessionEffort: sessionEffort ?? this.sessionEffort,
    notes: notes ?? this.notes,
    adjustmentReason: adjustmentReason ?? this.adjustmentReason,
    sets: sets,
  );
  WorkoutLog finish(DateTime at) => WorkoutLog(
    id: id,
    dayId: dayId,
    startedAt: startedAt,
    finishedAt: at,
    sessionEffort: sessionEffort,
    notes: notes,
    adjustmentReason: adjustmentReason,
    sets: sets,
  );
  Map<String, Object?> toJson() => {
    'id': id,
    'routine_day_id': dayId,
    'started_at': startedAt.toUtc().toIso8601String(),
    'finished_at': finishedAt?.toUtc().toIso8601String(),
    'session_effort': sessionEffort,
    'notes': notes,
    'adjustment_reason': adjustmentReason,
    'sets': sets,
  };
  factory WorkoutLog.fromJson(Map<String, dynamic> json) => WorkoutLog(
    id: json['id'],
    dayId: json['routine_day_id'],
    startedAt: DateTime.parse(json['started_at']),
    finishedAt: DateTime.tryParse(json['finished_at'] ?? ''),
    sessionEffort: json['session_effort'] as String?,
    notes: json['notes'] as String? ?? '',
    adjustmentReason: json['adjustment_reason'] as String? ?? '',
    sets: (json['sets'] as List)
        .map((s) => Map<String, Object?>.from(s as Map))
        .toList(),
  );
}
