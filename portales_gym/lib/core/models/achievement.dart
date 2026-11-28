enum AchievementCategory {
  asistencia,
  entrenamiento,
  fuerza,
  constancia,
  social,
  nutricion,
  exploracion,
  elite;

  String get label => switch (this) {
    asistencia => 'Asistencia',
    entrenamiento => 'Entrenamiento',
    fuerza => 'Fuerza',
    constancia => 'Constancia',
    social => 'Social',
    nutricion => 'Nutrición',
    exploracion => 'Exploración',
    elite => 'Élite',
  };
}

class Achievement {
  const Achievement({
    required this.id,
    required this.category,
    required this.title,
    required this.description,
    required this.icon,
    required this.difficulty,
    required this.threshold,
    required this.metric,
  });

  final String id;
  final AchievementCategory category;
  final String title;
  final String description;
  final String icon;
  final int difficulty;
  final int threshold;
  final String metric;

  factory Achievement.fromJson(Map<String, dynamic> json) => Achievement(
    id: json['id'] as String,
    category: AchievementCategory.values.firstWhere(
      (c) => c.name == json['category'],
      orElse: () => AchievementCategory.asistencia,
    ),
    title: json['title'] as String,
    description: json['description'] as String,
    icon: json['icon'] as String? ?? 'emoji_events',
    difficulty: (json['difficulty'] as num).toInt(),
    threshold: (json['threshold'] as num).toInt(),
    metric: json['metric'] as String,
  );
}

/// Progreso que calcula el servidor; solo él desbloquea.
class AchievementStatus {
  const AchievementStatus({
    required this.id,
    required this.progress,
    this.unlockedAt,
  });

  factory AchievementStatus.fromJson(Map<String, dynamic> json) =>
      AchievementStatus(
        id: json['achievement_key'] as String,
        progress: (json['progress'] as num? ?? 0).toInt(),
        unlockedAt: DateTime.tryParse(json['unlocked_on'] as String? ?? ''),
      );

  final String id;
  final int progress;
  final DateTime? unlockedAt;
}

enum AchievementEvent {
  cardViewed('card_viewed'),
  recipeViewed('recipe_viewed');

  const AchievementEvent(this.key);
  final String key;
}

class AchievementProgress {
  const AchievementProgress({
    required this.achievement,
    required this.current,
    this.unlockedAt,
  });

  final Achievement achievement;
  final int current;
  final DateTime? unlockedAt;

  bool get unlocked => unlockedAt != null;
  int get safeThreshold =>
      achievement.threshold < 1 ? 1 : achievement.threshold;
  int get safeCurrent => current.clamp(0, safeThreshold).toInt();
  double get progress => safeCurrent / safeThreshold;
  String get progressLabel => '$safeCurrent / $safeThreshold';
}
