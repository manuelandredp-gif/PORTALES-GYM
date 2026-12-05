import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/errors/failure.dart';
import 'package:portales_gym/core/errors/result.dart';
import 'package:portales_gym/core/models/onboarding_draft.dart';
import 'package:portales_gym/core/models/training.dart';
import 'package:portales_gym/core/models/workout_sync.dart';
import 'package:portales_gym/core/models/nutrition.dart';
import 'package:portales_gym/core/repositories/training_repository.dart';
import 'package:portales_gym/core/repositories/nutrition_repository.dart';
import 'package:portales_gym/data/feature_providers.dart';
import 'package:portales_gym/data/providers.dart';
import 'package:portales_gym/socio/features/training/training_providers.dart';
import 'package:portales_gym/socio/features/nutrition/nutrition_controller.dart';
import 'package:portales_gym/socio/features/onboarding/application/onboarding_controller.dart';

import '../support/fake_member_repository.dart';

class _Member extends FakeMemberRepository {
  bool fail = false;
  int completions = 0;
  Completer<Result<void>>? pending;
  @override
  Future<Result<void>> completeOnboarding(OnboardingDraft value) async {
    completions++;
    if (pending != null) return pending!.future;
    if (fail) return const Fallo(SinConexion());
    return super.completeOnboarding(value);
  }
}

class _Training implements TrainingRepository {
  int generations = 0;
  @override
  Future<Result<void>> generateRoutine() async {
    generations++;
    return Result.ok();
  }

  @override
  Future<Result<TrainingRoutine?>> loadRoutine() async => const Exito(null);
  @override
  Future<Result<WorkoutLog?>> loadWorkout(String dayId) async =>
      const Exito(null);
  @override
  Future<Result<void>> saveWorkout(WorkoutLog workout) async => Result.ok();
  @override
  Future<Result<void>> discardWorkout(WorkoutLog workout) async => Result.ok();
  @override
  Future<int> pendingCount() async => 0;
  @override
  Stream<List<PendingWorkoutSync>> watchPendingWorkouts() =>
      Stream.value(const []);
  @override
  Future<void> synchronize({bool retryRejected = false}) async {}
  @override
  Future<Result<List<Map<String, dynamic>>>> history() async => const Exito([]);
  @override
  Future<Result<List<Map<String, dynamic>>>> records() async => const Exito([]);
}

class _Nutrition implements NutritionRepository {
  int generations = 0;
  bool fail = false;
  @override
  Future<Result<void>> generatePlan() async {
    generations++;
    return fail ? const Fallo(SinConexion()) : Result.ok();
  }

  @override
  Future<Result<NutritionPlan?>> loadPlan() async => const Exito(null);
  @override
  Future<NutritionPlan?> cachedPlan() async => null;
  @override
  Future<List<Recipe>?> cachedCatalog() async => null;
  @override
  Future<Result<List<Recipe>>> recommendations(String mealType) async =>
      const Exito([]);
  @override
  Future<Result<List<Recipe>>> catalog() async => const Exito([]);
  @override
  Future<Result<Recipe>> recipe(String id) async =>
      const Fallo(DatosInvalidos('Receta no disponible'));
  @override
  Future<Result<void>> substitute({
    required String planId,
    required String mealId,
    required String currentRecipeId,
    required String recipeId,
    required DateTime date,
  }) async => Result.ok();
}

OnboardingDraft _draft() => OnboardingDraft(
  step: 12,
  answers: {
    'goal': 'musculo',
    'weight_kg': 80,
    'height_cm': 180,
    'age': 30,
    'sex': 'masculino',
    'train_mode': 'full_body',
    'level': 'intermedio',
    'days_per_week': 4,
    'focus_zones': ['pecho', 'espalda'],
    'diet_mode': 'omnivora',
    'allergies_confirmed': true,
    'has_limitations': 'false',
  },
);

void main() {
  test(
    'formulario breve salta decisiones técnicas y conserva alertas de salud',
    () {
      final draft = _draft().change('simplified_onboarding', true);
      expect(draft.visibleSteps, hasLength(11));
      expect(draft.atStep(2).adjacentStep(1), 4);
      expect(draft.atStep(4).adjacentStep(-1), 2);
      expect(draft.atStep(5).adjacentStep(1), 7);
      expect(draft.atStep(8).adjacentStep(1), 10);
      expect(
        draft.change('allergies_confirmed', false).validateAll(),
        'Confirma tus alergias o indica que no tienes.',
      );
      expect(
        draft.change('days_per_week', 3).serverAnswers['train_mode'],
        'full_body',
      );
      expect(draft.serverAnswers['focus_zones'], hasLength(6));
      final fourDays = draft.change('days_per_week', 4);
      expect(fourDays.serverAnswers['train_mode'], 'upper_lower');
      final experienced = draft
          .change('days_per_week', 5)
          .change('level', 'intermedio')
          .change('training_status', 'consistent')
          .change('session_minutes', 60);
      expect(experienced.serverAnswers['train_mode'], 'ppl');
      expect(
        experienced.change('session_minutes', 30).serverAnswers['train_mode'],
        'upper_lower',
      );
      expect(
        experienced.change('level', 'principiante').serverAnswers['train_mode'],
        'upper_lower',
      );
      expect(_draft().atStep(2).adjacentStep(1), 3);
    },
  );

  for (final fail in [false, true]) {
    test(
      'finalizar controller: RPC ${fail ? 'falla y permite reintento' : 'confirma y genera planes'}',
      () async {
        final member = _Member()
          ..draft = _draft()
          ..fail = fail;
        final training = _Training();
        final nutrition = _Nutrition();
        final c = ProviderContainer(
          overrides: [
            identidadSesionProvider.overrideWith(
              (ref) => Stream.value('member-a'),
            ),
            memberRepositoryProvider.overrideWithValue(member),
            trainingRepositoryProvider.overrideWithValue(training),
            nutritionRepositoryProvider.overrideWithValue(nutrition),
          ],
        );
        final sub = c.listen(onboardingControllerProvider, (_, _) {});
        addTearDown(() {
          sub.close();
          c.dispose();
        });
        await c.read(onboardingControllerProvider.future);
        final ctrl = c.read(onboardingControllerProvider.notifier);
        await ctrl.finish();
        expect(c.read(onboardingControllerProvider).value?.complete, !fail);
        expect(training.generations, fail ? 0 : 1);
        expect(nutrition.generations, fail ? 0 : 1);
        expect(member.draft.step, fail ? 12 : 13);
        if (fail) {
          expect(c.read(onboardingControllerProvider).value?.error, isNotNull);
          member.fail = false;
          await ctrl.finish();
          expect(c.read(onboardingControllerProvider).value?.complete, isTrue);
          expect(training.generations, 1);
        }
      },
    );
  }
  test(
    'logout durante cierre no genera planes ni completa otra cuenta',
    () async {
      final pending = Completer<Result<void>>();
      final member = _Member()
        ..draft = _draft()
        ..pending = pending;
      final training = _Training();
      final nutrition = _Nutrition();
      final ses = StreamController<String?>.broadcast();
      final c = ProviderContainer(
        overrides: [
          identidadSesionProvider.overrideWith((ref) async* {
            yield 'member-a';
            yield* ses.stream;
          }),
          memberRepositoryProvider.overrideWithValue(member),
          trainingRepositoryProvider.overrideWithValue(training),
          nutritionRepositoryProvider.overrideWithValue(nutrition),
        ],
      );
      final sub = c.listen(onboardingControllerProvider, (_, _) {});
      addTearDown(() async {
        sub.close();
        c.dispose();
        await ses.close();
      });
      await c.read(onboardingControllerProvider.future);
      final closing = c.read(onboardingControllerProvider.notifier).finish();
      ses.add(null);
      await Future<void>.delayed(Duration.zero);
      await c.pump();
      pending.complete(Result.ok());
      await closing;
      expect(training.generations, 0);
      expect(nutrition.generations, 0);
      expect(c.read(onboardingControllerProvider).hasError, isTrue);
    },
  );
  test('fallo al preparar comidas no se declara como plan listo', () async {
    final member = _Member()..draft = _draft();
    final nutrition = _Nutrition()..fail = true;
    final c = ProviderContainer(
      overrides: [
        identidadSesionProvider.overrideWith((_) => Stream.value('member-a')),
        memberRepositoryProvider.overrideWithValue(member),
        trainingRepositoryProvider.overrideWithValue(_Training()),
        nutritionRepositoryProvider.overrideWithValue(nutrition),
      ],
    );
    final sub = c.listen(onboardingControllerProvider, (_, _) {});
    addTearDown(() {
      sub.close();
      c.dispose();
    });
    await c.read(onboardingControllerProvider.future);
    await c.read(onboardingControllerProvider.notifier).finish();
    final state = c.read(onboardingControllerProvider).value!;
    expect(state.complete, isTrue);
    expect(state.draft.step, 13);
    expect(state.trainingReady, isTrue);
    expect(state.nutritionReady, isFalse);
    expect(state.error, contains('Alimentación'));
  });
}
