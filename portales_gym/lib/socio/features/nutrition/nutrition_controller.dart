import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/nutrition.dart';
import '../../../core/domain/services/recipe_search_index.dart';
import '../../../core/repositories/nutrition_repository.dart';
import '../../../data/feature_providers.dart';
import '../../../data/providers.dart';
import '../../../data/repositories/supabase_nutrition_repository.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

final nutritionRepositoryProvider = Provider<NutritionRepository>((ref) {
  // .value conserva el gimnasio mientras se recarga; select evita
  // reconstruir el repositorio (y recargar cada pestaña) si no cambia.
  final member = ref.watch(
    memberContextProvider.select(
      (s) => (id: s.value?.id, gymId: s.value?.gymId),
    ),
  );
  final uid = ref.watch(identidadSesionProvider).asData?.value;
  return SupabaseNutritionRepository(
    Supabase.instance.client,
    ref.watch(localDatabaseProvider),
    gymId: member.id == uid ? member.gymId : null,
  );
});

class NutritionState {
  const NutritionState({this.plan, this.busy = false, this.message});
  final NutritionPlan? plan;
  final bool busy;
  final String? message;
}

class NutritionController extends AsyncNotifier<NutritionState> {
  @override
  Future<NutritionState> build() async {
    // Esperar la sesión evita cargar dos veces al abrir (cargando → lista).
    await ref.watch(identidadSesionProvider.future);
    final repository = ref.watch(nutritionRepositoryProvider);
    final cached = await repository.cachedPlan();
    if (cached != null) {
      // Muestra al instante lo guardado y lo actualiza desde el servidor.
      unawaited(Future(_refresh));
      return NutritionState(plan: cached);
    }
    final result = await repository.loadPlan();
    if (result.falloOnull != null) throw result.falloOnull!;
    return NutritionState(plan: result.valorOnull);
  }

  /// Actualización en segundo plano: si falla, se conserva el plan visible.
  Future<void> _refresh() async {
    final result = await ref.read(nutritionRepositoryProvider).loadPlan();
    if (!ref.mounted || !result.esExito) return;
    final current = state.value;
    if (current == null || current.busy) return;
    state = AsyncData(NutritionState(plan: result.valorOnull));
  }

  Future<void> generate() async {
    final current = state.value ?? const NutritionState();
    if (current.busy) return;
    state = AsyncData(NutritionState(plan: current.plan, busy: true));
    final result = await ref.read(nutritionRepositoryProvider).generatePlan();
    if (!ref.mounted) return;
    if (result.esExito) {
      await _reload();
    } else {
      state = AsyncData(
        NutritionState(plan: current.plan, message: result.falloOnull?.mensaje),
      );
    }
  }

  Future<void> substitute(
    String planId,
    PlannedMeal meal,
    Recipe recipe,
    DateTime date,
  ) async {
    final current = state.value;
    if (current == null || current.plan == null || current.busy) return;
    state = AsyncData(NutritionState(plan: current.plan, busy: true));
    final result = await ref
        .read(nutritionRepositoryProvider)
        .substitute(
          planId: planId,
          mealId: meal.id,
          currentRecipeId: meal.recipe.id,
          recipeId: recipe.id,
          date: date,
        );
    if (!ref.mounted) return;
    if (result.esExito) {
      await _reload();
    } else {
      state = AsyncData(
        NutritionState(plan: current.plan, message: result.falloOnull?.mensaje),
      );
    }
  }

  Future<void> _reload() async {
    final result = await ref.read(nutritionRepositoryProvider).loadPlan();
    if (!ref.mounted) return;
    state = AsyncData(
      NutritionState(
        plan: result.valorOnull,
        message: result.falloOnull?.mensaje,
      ),
    );
  }
}

final nutritionControllerProvider =
    AsyncNotifierProvider.autoDispose<NutritionController, NutritionState>(
      NutritionController.new,
      retry: (_, _) => null,
    );

/// El recetario abre con el catálogo guardado y lo actualiza por detrás; si
/// no hay nada guardado, espera al servidor.
class RecipeCatalogController extends AsyncNotifier<List<Recipe>> {
  @override
  Future<List<Recipe>> build() async {
    await ref.watch(identidadSesionProvider.future);
    final repository = ref.watch(nutritionRepositoryProvider);
    final cached = await repository.cachedCatalog();
    if (cached != null && cached.isNotEmpty) {
      unawaited(Future(_refresh));
      return cached;
    }
    final result = await repository.catalog();
    if (result.falloOnull != null) throw result.falloOnull!;
    return result.valorOnull!;
  }

  Future<void> _refresh() async {
    final result = await ref.read(nutritionRepositoryProvider).catalog();
    if (!ref.mounted || !result.esExito) return;
    state = AsyncData(result.valorOnull!);
  }
}

final recipeCatalogProvider =
    AsyncNotifierProvider<RecipeCatalogController, List<Recipe>>(
      RecipeCatalogController.new,
      retry: (_, _) => null,
    );
final recipeSearchIndexProvider = Provider<AsyncValue<RecipeSearchIndex>>(
  (ref) => ref.watch(recipeCatalogProvider).whenData(RecipeSearchIndex.new),
);
final recipeRecommendationsProvider = FutureProvider.autoDispose
    .family<List<Recipe>, String>((ref, type) async {
      ref.watch(sesionProvider);
      final result = await ref
          .watch(nutritionRepositoryProvider)
          .recommendations(type);
      if (result.falloOnull != null) throw result.falloOnull!;
      return result.valorOnull!;
    });
