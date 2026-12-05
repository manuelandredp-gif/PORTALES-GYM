import 'package:portales_gym/core/errors/result.dart';
import 'package:portales_gym/core/models/nutrition.dart';
import 'package:portales_gym/core/models/training.dart';
import 'package:portales_gym/core/models/workout_sync.dart';
import 'package:portales_gym/core/repositories/nutrition_repository.dart';
import 'package:portales_gym/core/repositories/training_repository.dart';
import 'package:portales_gym/socio/features/nutrition/nutrition_controller.dart';

/// Datos de escenario solo para revisar diseño, nunca se incluyen en la app.
const previewRoutine = TrainingRoutine(
  id: 'routine-preview',
  title: 'Fuerza y movimiento',
  source: 'coach',
  days: [
    TrainingDay(
      id: 'day-preview',
      name: 'Tren inferior',
      index: 1,
      items: [
        TrainingItem(
          id: 'item-preview',
          exerciseId: 'exercise-preview',
          name: 'Prensa de piernas',
          sets: 3,
          reps: 10,
          restSeconds: 90,
          instructions: 'Consulta la técnica con tu entrenador.',
        ),
      ],
    ),
    TrainingDay(
      id: 'day-preview-2',
      name: 'Tren superior',
      index: 2,
      items: [],
    ),
  ],
);
final previewRecipe = Recipe(
  id: 'recipe-preview',
  name: 'Pollo con arroz y verduras',
  kcal: 520,
  protein: 35,
  carbs: 65,
  fat: 13,
  minutes: 25,
  instructions: ['Prepara los ingredientes.', 'Cocina y sirve.'],
  mealTypes: ['almuerzo'],
);
final previewPlan = NutritionPlan(
  id: 'plan-preview',
  targetKcal: 1800,
  targetProtein: 100,
  targetCarbs: 225,
  targetFat: 55,
  meals: [
    PlannedMeal(
      id: 'meal-preview',
      type: 'almuerzo',
      recipe: previewRecipe,
      multiplier: 1,
    ),
  ],
  policyId: 'test',
  policyVersion: 1,
);

class PreviewTrainingRepository implements TrainingRepository {
  PreviewTrainingRepository({this.empty = false});
  final bool empty;
  WorkoutLog? workout;
  @override
  Future<Result<TrainingRoutine?>> loadRoutine() async =>
      Exito(empty ? null : previewRoutine);
  @override
  Future<Result<void>> generateRoutine() async => const Exito(null);
  @override
  Future<Result<WorkoutLog?>> loadWorkout(String dayId) async => Exito(workout);
  @override
  Future<Result<void>> saveWorkout(WorkoutLog value) async {
    workout = value;
    return const Exito(null);
  }

  @override
  Future<Result<void>> discardWorkout(WorkoutLog value) async {
    workout = null;
    return const Exito(null);
  }

  @override
  Future<int> pendingCount() async => 0;
  @override
  Stream<List<PendingWorkoutSync>> watchPendingWorkouts() =>
      Stream.value(const []);
  @override
  Future<void> synchronize({bool retryRejected = false}) async {}
  @override
  Future<Result<List<Map<String, dynamic>>>> history() async => Exito(
    empty
        ? []
        : [
            {
              'started_at': '2026-10-11T16:00:00Z',
              'finished_at': '2026-10-11T16:45:00Z',
            },
          ],
  );
  @override
  Future<Result<List<Map<String, dynamic>>>> records() async => const Exito([]);
}

class PreviewNutritionRepository implements NutritionRepository {
  PreviewNutritionRepository({this.empty = false});
  final bool empty;
  @override
  Future<Result<NutritionPlan?>> loadPlan() async =>
      Exito(empty ? null : previewPlan);
  @override
  Future<NutritionPlan?> cachedPlan() async => null;
  @override
  Future<List<Recipe>?> cachedCatalog() async => null;
  @override
  Future<Result<void>> generatePlan() async => const Exito(null);
  @override
  Future<Result<List<Recipe>>> recommendations(String mealType) async =>
      Exito([previewRecipe]);
  @override
  Future<Result<List<Recipe>>> catalog() async => Exito([previewRecipe]);
  @override
  Future<Result<Recipe>> recipe(String id) async => Exito(previewRecipe);
  @override
  Future<Result<void>> substitute({
    required String planId,
    required String mealId,
    required String currentRecipeId,
    required String recipeId,
    required DateTime date,
  }) async => const Exito(null);
}

/// Catálogo fijo para pruebas de pantallas que leen recipeCatalogProvider.
class FixedRecipeCatalog extends RecipeCatalogController {
  FixedRecipeCatalog(this.recipes);
  final List<Recipe> recipes;
  @override
  Future<List<Recipe>> build() async => recipes;
}
