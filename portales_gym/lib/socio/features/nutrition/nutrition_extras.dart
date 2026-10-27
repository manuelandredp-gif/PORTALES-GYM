import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/result.dart';
import '../../../core/models/pantry.dart';
import '../../../core/repositories/nutrition_extras_repository.dart';
import '../../../data/providers.dart';
import 'nutrition_controller.dart';

final nutritionExtrasRepositoryProvider = Provider<NutritionExtrasRepository?>((
  ref,
) {
  final repository = ref.watch(nutritionRepositoryProvider);
  return repository is NutritionExtrasRepository
      ? repository as NutritionExtrasRepository
      : null;
});
T _value<T>(Result<T> result) {
  if (result.falloOnull != null) throw result.falloOnull!;
  return result.valorOnull as T;
}

final pantryFoodsProvider = FutureProvider<List<Map<String, dynamic>>>((
  ref,
) async {
  ref.watch(identidadSesionProvider);
  final repo = ref.watch(nutritionExtrasRepositoryProvider);
  return repo == null ? [] : _value(await repo.foods());
}, retry: (_, _) => null);
final pantryFoodIndexProvider = Provider<AsyncValue<List<PantryFood>>>(
  (ref) => ref
      .watch(pantryFoodsProvider)
      .whenData((rows) => List.unmodifiable(rows.map(PantryFood.fromJson))),
);
final pantrySearchProvider = Provider.autoDispose
    .family<
      AsyncValue<PantrySearchResult>,
      ({String query, String group, String? selected})
    >(
      (ref, filter) => ref
          .watch(pantryFoodIndexProvider)
          .whenData(
            (foods) => PantrySearchResult(
              foods,
              filter.query,
              filter.group,
              filter.selected,
            ),
          ),
    );
final weightHistoryProvider = FutureProvider<List<Map<String, dynamic>>>((
  ref,
) async {
  ref.watch(identidadSesionProvider);
  final repo = ref.watch(nutritionExtrasRepositoryProvider);
  return repo == null ? [] : _value(await repo.weights());
}, retry: (_, _) => null);
final recipeFavoritesProvider = FutureProvider<Set<String>>((ref) async {
  ref.watch(identidadSesionProvider);
  final repo = ref.watch(nutritionExtrasRepositoryProvider);
  return repo == null ? {} : _value(await repo.favorites());
}, retry: (_, _) => null);
final completedMealsProvider = FutureProvider.family<Set<String>, String>((
  ref,
  date,
) async {
  ref.watch(identidadSesionProvider);
  final repo = ref.watch(nutritionExtrasRepositoryProvider);
  return repo == null ? {} : _value(await repo.completed(date));
}, retry: (_, _) => null);
