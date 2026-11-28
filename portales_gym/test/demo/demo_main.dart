// MODO DEMO de la app del socio: sesión y datos simulados, sin servidor.
//
// Sirve para recorrer las pantallas en un emulador o teléfono sin contraseña:
//   flutter run -t test/demo/demo_main.dart
// Con --dart-define=DEMO_CUESTIONARIO=true empieza por el cuestionario inicial.
// Supabase se inicia contra una dirección inexistente: lo que no está simulado
// falla como sin conexión, igual que en la app real.
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:portales_gym/core/errors/result.dart';
import 'package:portales_gym/core/models/achievement.dart';
import 'package:portales_gym/core/models/member_context.dart';
import 'package:portales_gym/core/repositories/achievement_repository.dart';
import 'package:portales_gym/data/feature_providers.dart';
import 'package:portales_gym/data/local/local_database.dart';
import 'package:portales_gym/data/providers.dart';
import 'package:portales_gym/data/supabase/supabase_init.dart';
import 'package:portales_gym/socio/features/nutrition/nutrition_controller.dart';
import 'package:portales_gym/socio/features/training/training_providers.dart';
import 'package:portales_gym/socio/socio_app.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../support/fake_auth_repository.dart';
import '../support/fake_member_repository.dart';
import '../support/preview_repositories.dart';

class _DemoAchievements implements AchievementRepository {
  static const _catalog = [
    Achievement(
      id: 'primer-check-in',
      category: AchievementCategory.asistencia,
      title: 'Primera visita',
      description: 'Registra tu primera asistencia.',
      icon: 'login',
      difficulty: 1,
      threshold: 1,
      metric: 'checkins',
    ),
    Achievement(
      id: 'racha-3',
      category: AchievementCategory.asistencia,
      title: 'Racha de 3 días',
      description: 'Asiste 3 días seguidos.',
      icon: 'local_fire_department',
      difficulty: 13,
      threshold: 3,
      metric: 'best_streak',
    ),
  ];
  @override
  Future<Result<List<Achievement>>> catalog() async => const Exito(_catalog);
  @override
  Future<Result<List<AchievementStatus>>> refresh({
    required String memberId,
  }) async => Exito([
    AchievementStatus(
      id: 'primer-check-in',
      progress: 1,
      unlockedAt: DateTime.utc(2026, 11, 20),
    ),
    const AchievementStatus(id: 'racha-3', progress: 2),
  ]);
  @override
  Future<Result<void>> recordEvent({
    required String memberId,
    required AchievementEvent event,
    String? recipeId,
  }) async => const Exito(null);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: 'https://demo.invalid',
    publishableKey: 'demo',
  );
  final auth = FakeAuthRepository(sesionInicial: true);
  runApp(
    ProviderScope(
      overrides: [
        estadoConexionProvider.overrideWith(
          (ref) async => EstadoConexion.conectado,
        ),
        authRepositoryProvider.overrideWithValue(auth),
        memberRepositoryProvider.overrideWithValue(
          FakeMemberRepository(
            context: MemberContext(
              id: 'member-a',
              gymId: 'gym-a',
              name: 'Ana Demo',
              email: 'ana@portales.test',
              role: 'socio',
              memberCode: 'PG-0001',
              healthConsent: true,
              onboardingDone: !const bool.fromEnvironment('DEMO_CUESTIONARIO'),
              membershipStart: DateTime(2026, 11, 1),
              membershipEnd: DateTime(2026, 12, 31),
              membershipStatus: 'activa',
            ),
          ),
        ),
        trainingRepositoryProvider.overrideWithValue(
          PreviewTrainingRepository(),
        ),
        nutritionRepositoryProvider.overrideWithValue(
          PreviewNutritionRepository(),
        ),
        achievementRepositoryProvider.overrideWithValue(_DemoAchievements()),
        localDatabaseProvider.overrideWith((ref) {
          final db = LocalDatabase(NativeDatabase.memory());
          ref.onDispose(db.close);
          return db;
        }),
      ],
      child: const SocioApp(),
    ),
  );
}
