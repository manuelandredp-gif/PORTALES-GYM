class TrainingCatalogExercise {
  const TrainingCatalogExercise({
    required this.id,
    required this.name,
    required this.zone,
    required this.equipment,
    this.alternateName = '',
    this.primaryMuscles = const [],
    this.instructions = '',
    this.libraryId = '',
    this.sourceId = '',
    this.skill,
    this.canAdd = false,
  });

  final String id, name, alternateName, zone, equipment, instructions;
  final List<String> primaryMuscles;
  final String libraryId, sourceId;
  final int? skill;
  final bool canAdd;

  factory TrainingCatalogExercise.fromJson(Map<String, dynamic> json) {
    final metadata = json['training_metadata'] as Map?;
    return TrainingCatalogExercise(
      id: json['id'] as String,
      name: json['name'] as String,
      alternateName: json['name_en'] as String? ?? '',
      zone: json['zone'] as String? ?? '',
      equipment: json['equipment'] as String? ?? '',
      primaryMuscles:
          (json['primary_muscles'] as List?)?.whereType<String>().toList() ??
          const [],
      instructions: json['instructions_es'] as String? ?? '',
      libraryId: metadata?['library_id'] as String? ?? '',
      sourceId: json['source_id'] as String? ?? '',
      skill: (metadata?['skill'] as num?)?.toInt(),
      canAdd: json['can_add'] == true,
    );
  }
}
