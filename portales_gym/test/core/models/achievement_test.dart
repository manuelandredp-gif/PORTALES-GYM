import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/models/achievement.dart';
import 'package:portales_gym/socio/features/achievements/achievements_screen.dart';

import '../../support/achievement_catalog.dart';

void main() {
  test('Achievement.fromJson parsea los campos correctamente', () {
    final json = {
      'id': 'primera-visita',
      'category': 'asistencia',
      'title': 'Primera visita',
      'description': 'Registra tu primera asistencia en el gym.',
      'icon': 'directions_walk',
      'difficulty': 1,
      'threshold': 1,
      'metric': 'total_checkins',
    };
    final achievement = Achievement.fromJson(json);
    expect(achievement.id, 'primera-visita');
    expect(achievement.category, AchievementCategory.asistencia);
    expect(achievement.title, 'Primera visita');
    expect(achievement.difficulty, 1);
    expect(achievement.threshold, 1);
    expect(achievement.metric, 'total_checkins');
    expect(achievement.icon, 'directions_walk');
  });

  test('fromJson usa asistencia como categoría fallback', () {
    final json = {
      'id': 'test',
      'category': 'desconocida',
      'title': 'Test',
      'description': 'Desc',
      'icon': 'star',
      'difficulty': 1,
      'threshold': 1,
      'metric': 'x',
    };
    expect(Achievement.fromJson(json).category, AchievementCategory.asistencia);
  });

  test('AchievementProgress calcula progreso correctamente', () {
    const a = Achievement(
      id: 'test',
      category: AchievementCategory.fuerza,
      title: 'Test',
      description: 'Desc',
      icon: 'star',
      difficulty: 10,
      threshold: 50,
      metric: 'total_prs',
    );
    final progress = AchievementProgress(achievement: a, current: 25);
    expect(progress.unlocked, false);
    expect(progress.progress, 0.5);
    expect(progress.progressLabel, '25 / 50');

    final done = AchievementProgress(
      achievement: a,
      current: 50,
      unlockedAt: DateTime(2026, 10, 18),
    );
    expect(done.unlocked, true);
    expect(done.progress, 1.0);
  });

  test('AchievementCategory.label devuelve nombre en español', () {
    expect(AchievementCategory.asistencia.label, 'Asistencia');
    expect(AchievementCategory.elite.label, 'Élite');
    expect(AchievementCategory.nutricion.label, 'Nutrición');
    expect(AchievementCategory.exploracion.label, 'Exploración');
  });

  test('AchievementStatus lee la respuesta del servidor', () {
    final status = AchievementStatus.fromJson({
      'achievement_key': 'racha-5',
      'progress': 3,
      'unlocked_on': null,
    });
    expect(status.id, 'racha-5');
    expect(status.progress, 3);
    expect(status.unlockedAt, isNull);
    expect(
      AchievementStatus.fromJson({
        'achievement_key': 'racha-3',
        'progress': 3,
        'unlocked_on': '2026-10-18T12:00:00+00:00',
      }).unlockedAt,
      DateTime.utc(2026, 10, 18, 12),
    );
  });

  group('catálogo publicado en la migración', () {
    final catalog = migrationCatalog();
    final sql = File('../supabase/migrations/20261018000100_achievements.sql')
        .readAsStringSync();

    test('80 logros con ids únicos y todas las categorías', () {
      expect(catalog, hasLength(80));
      expect(catalog.map((a) => a.id).toSet(), hasLength(80));
      expect(
        catalog.map((a) => a.category).toSet(),
        AchievementCategory.values.toSet(),
      );
    });

    test('cada uno más difícil que el anterior: dificultad única 1..80', () {
      expect(catalog.map((a) => a.difficulty), [
        for (var i = 1; i <= 80; i++) i,
      ]);
    });

    test('en una misma métrica, más dificultad exige más', () {
      final last = <String, Achievement>{};
      for (final a in catalog) {
        final previous = last[a.metric];
        if (previous != null) {
          expect(
            a.threshold,
            greaterThan(previous.threshold),
            reason: '${a.id} no exige más que ${previous.id}',
          );
        }
        last[a.metric] = a;
      }
    });

    test('toda métrica la calcula el servidor', () {
      for (final metric in catalog.map((a) => a.metric).toSet()) {
        expect(
          metric == 'total_achievements' || sql.contains("'$metric',"),
          isTrue,
          reason: 'La métrica $metric no se calcula',
        );
      }
    });

    test('las 6 zonas bastan para Full body real', () {
      final zones = catalog.singleWhere((a) => a.id == 'todas-las-zonas');
      expect(zones.threshold, 6);
    });

    test('todos los íconos existen en la app', () {
      for (final a in catalog) {
        expect(
          achievementIcon(a.icon) != Icons.emoji_events ||
              a.icon == 'emoji_events',
          isTrue,
          reason: 'Ícono ${a.icon} sin mapear en ${a.id}',
        );
      }
    });
  });
}
