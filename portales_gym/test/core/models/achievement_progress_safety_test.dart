import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/models/achievement.dart';

void main() {
  const achievement = Achievement(
    id: 'safe-progress',
    category: AchievementCategory.constancia,
    title: 'Progreso seguro',
    description: '',
    icon: 'emoji_events',
    difficulty: 1,
    threshold: 3,
    metric: 'streak',
  );

  test('normaliza progreso remoto negativo o por encima del umbral', () {
    final negative = AchievementProgress(achievement: achievement, current: -1);
    final excessive = AchievementProgress(
      achievement: achievement,
      current: 99,
    );
    expect(negative.progress, 0);
    expect(negative.progressLabel, '0 / 3');
    expect(excessive.progress, 1);
    expect(excessive.progressLabel, '3 / 3');
  });

  test('un umbral inválido no produce infinito ni una barra inválida', () {
    const corrupted = Achievement(
      id: 'zero-threshold',
      category: AchievementCategory.constancia,
      title: 'Dato antiguo',
      description: '',
      icon: 'emoji_events',
      difficulty: 1,
      threshold: 0,
      metric: 'streak',
    );
    final progress = AchievementProgress(achievement: corrupted, current: 1);
    expect(progress.progress.isFinite, isTrue);
    expect(progress.progress, 1);
    expect(progress.progressLabel, '1 / 1');
  });
}
