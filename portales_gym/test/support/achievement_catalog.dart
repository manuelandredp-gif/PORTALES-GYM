import 'dart:io';

import 'package:portales_gym/core/errors/result.dart';
import 'package:portales_gym/core/models/achievement.dart';
import 'package:portales_gym/core/repositories/achievement_repository.dart';

final _row = RegExp(
  r"^\('([^']*)',\s*'([^']*)',\s*'([^']*)',\s*'((?:[^']|'')*)',\s*'([^']*)',\s*(\d+),\s*(\d+),\s*'([^']*)'\)",
  multiLine: true,
);

/// Catálogo real, leído de la migración que lo publica.
List<Achievement> migrationCatalog() {
  final sql = File('../supabase/migrations/20261018000100_achievements.sql')
      .readAsStringSync();
  return [
    for (final m in _row.allMatches(sql))
      Achievement(
        id: m[1]!,
        category: AchievementCategory.values.byName(m[2]!),
        title: m[3]!,
        description: m[4]!.replaceAll("''", "'"),
        icon: m[5]!,
        difficulty: int.parse(m[6]!),
        threshold: int.parse(m[7]!),
        metric: m[8]!,
      ),
  ]..sort((a, b) => a.difficulty.compareTo(b.difficulty));
}

const previewUnlocked = {
  'primera-visita',
  'onboarding-hecho',
  'primera-tarjeta',
  'primer-entrenamiento',
  'foto-perfil',
  'tres-visitas',
  'primera-semana',
  'perfil-completo',
  'primera-subida-peso',
  'tres-ejercicios',
  'racha-3',
  'cinco-entrenamientos',
  'diez-visitas',
  'racha-5',
  'racha-7',
};

const previewProgress = {
  'tres-mejoras': 2,
  'diez-subidas': 6,
  'kg-total-500': 320,
  'cinco-ejercicios': 4,
  'racha-14': 8,
  'veinticinco-visitas': 15,
};

class PreviewAchievementRepository implements AchievementRepository {
  @override
  Future<Result<List<Achievement>>> catalog() async =>
      Exito(migrationCatalog());

  @override
  Future<Result<List<AchievementStatus>>> refresh({
    required String memberId,
  }) async => Exito([
    for (final a in migrationCatalog())
      AchievementStatus(
        id: a.id,
        progress: previewUnlocked.contains(a.id)
            ? a.threshold
            : previewProgress[a.id] ?? 0,
        unlockedAt: previewUnlocked.contains(a.id)
            ? DateTime.utc(2026, 10, 10)
            : null,
      ),
  ]);

  @override
  Future<Result<void>> recordEvent({
    required String memberId,
    required AchievementEvent event,
    String? recipeId,
  }) async => Result.ok();
}
