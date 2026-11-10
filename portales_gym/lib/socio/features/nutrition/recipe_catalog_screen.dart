import '../../../data/providers.dart';
import '../../../core/domain/services/nutrition_calculator.dart';
import 'nutrition_extras.dart';
import 'favorite_button.dart';
import '../../../core/models/recipe_filter.dart';

import 'dart:async';

import 'recipe_photo.dart';
import 'meal_extras_editor.dart';

import 'package:flutter/material.dart';

import '../../../design_system/design_system.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/nutrition.dart';
import 'nutrition_controller.dart';
import 'nutrition_screen.dart';

class RecipeCatalogScreen extends ConsumerStatefulWidget {
  const RecipeCatalogScreen({super.key});
  @override
  ConsumerState<RecipeCatalogScreen> createState() =>
      _RecipeCatalogScreenState();
}

class _RecipeCatalogScreenState extends ConsumerState<RecipeCatalogScreen> {
  String _search = '';
  int? _minutes;
  double _maxKcal = double.infinity;
  String? _category, _tag;
  bool _favoritesOnly = false;
  final _searchField = TextEditingController();
  Timer? _searchDebounce;
  void _searchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 200), () {
      if (mounted) setState(() => _search = value);
    });
  }

  void _submitSearch(String value) {
    _searchDebounce?.cancel();
    setState(() => _search = value);
  }

  void _resetFilters() {
    _searchDebounce?.cancel();
    _searchField.clear();
    setState(() {
      _search = '';
      _minutes = null;
      _maxKcal = double.infinity;
      _category = _tag = null;
      _favoritesOnly = false;
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchField.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Recetario')),
    body: GymBackdrop(
      child: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const MobileHeading(
                      title: 'Recetas para tu día',
                      description: 'Ingredientes y preparación paso a paso. Tu plan aplica tus preferencias y alergias.',
                    ),
                    if (ref.watch(recipeCatalogProvider).value
                        case final recipes?)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Text(
                          '${recipes.length} recetas con gramos y cálculo INS',
                        ),
                      ),
                    TextField(
                      controller: _searchField,
                      decoration: InputDecoration(
                        labelText: 'Buscar receta',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: ValueListenableBuilder<TextEditingValue>(
                          valueListenable: _searchField,
                          builder: (_, value, _) => value.text.isEmpty
                              ? const SizedBox.shrink()
                              : IconButton(
                                  tooltip: 'Borrar búsqueda',
                                  icon: const Icon(Icons.close),
                                  onPressed: () {
                                    _searchField.clear();
                                    _submitSearch('');
                                  },
                                ),
                        ),
                      ),
                      onChanged: _searchChanged,
                      onSubmitted: _submitSearch,
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        PopupMenuButton<int>(
                          tooltip: 'Tiempo máximo',
                          onSelected: (v) =>
                              setState(() => _minutes = v == 0 ? null : v),
                          itemBuilder: (_) => [
                            for (final v in [0, 15, 30, 60])
                              PopupMenuItem(
                                value: v,
                                child: Text(
                                  v == 0 ? 'Cualquier tiempo' : 'Hasta $v min',
                                ),
                              ),
                          ],
                          child: Chip(
                            label: Text(
                              _minutes == null ? 'Tiempo' : '≤ $_minutes min',
                            ),
                          ),
                        ),
                        PopupMenuButton<double>(
                          tooltip: 'Calorías máximas',
                          onSelected: (v) => setState(() => _maxKcal = v),
                          itemBuilder: (_) => [
                            for (final v in [
                              300.0,
                              500.0,
                              800.0,
                              double.infinity,
                            ])
                              PopupMenuItem(
                                value: v,
                                child: Text(
                                  v.isFinite
                                      ? 'Hasta $v kcal'
                                      : 'Cualquier cantidad',
                                ),
                              ),
                          ],
                          child: Chip(
                            label: Text(
                              _maxKcal.isFinite
                                  ? '≤ ${_maxKcal.round()} kcal'
                                  : 'Calorías',
                            ),
                          ),
                        ),
                        PopupMenuButton<String>(
                          tooltip: 'Categoría',
                          onSelected: (v) =>
                              setState(() => _category = v.isEmpty ? null : v),
                          itemBuilder: (_) => [
                            for (final v in [
                              '',
                              'desayuno',
                              'almuerzo',
                              'cena',
                              'snack',
                            ])
                              PopupMenuItem(
                                value: v,
                                child: Text(
                                  v.isEmpty ? 'Todas las categorías' : v,
                                ),
                              ),
                          ],
                          child: Chip(label: Text(_category ?? 'Categoría')),
                        ),
                        PopupMenuButton<String>(
                          tooltip: 'Etiqueta',
                          onSelected: (v) =>
                              setState(() => _tag = v.isEmpty ? null : v),
                          itemBuilder: (_) => [
                            for (final v in [
                              '',
                              'vegetariana',
                              'sin_gluten',
                              'economica',
                              'alta_proteina',
                            ])
                              PopupMenuItem(
                                value: v,
                                child: Text(
                                  v.isEmpty
                                      ? 'Todas las etiquetas'
                                      : v.replaceAll('_', ' '),
                                ),
                              ),
                          ],
                          child: Chip(
                            label: Text(
                              (_tag ?? 'Etiqueta').replaceAll('_', ' '),
                            ),
                          ),
                        ),
                        FilterChip(
                          label: const Text('Favoritas'),
                          selected: _favoritesOnly,
                          onSelected: (v) => setState(() => _favoritesOnly = v),
                        ),
                      ],
                    ),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton.icon(
                        onPressed: _resetFilters,
                        icon: const Icon(
                          Icons.filter_alt_off_outlined,
                          size: 18,
                        ),
                        label: const Text('Limpiar filtros'),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
            ref
                .watch(recipeSearchIndexProvider)
                .when(
                  loading: () => const SliverToBoxAdapter(
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (_, _) => SliverToBoxAdapter(
                    child: FilledButton(
                      onPressed: () => ref.invalidate(recipeCatalogProvider),
                      child: const Text('Reintentar carga del catálogo'),
                    ),
                  ),
                  data: (index) {
                    final favorites =
                        ref.watch(recipeFavoritesProvider).value ??
                        const <String>{};
                    final filter = RecipeFilter(
                      search: _search,
                      maxMinutes: _minutes,
                      maxKcal: _maxKcal,
                      category: _category,
                      tag: _tag,
                      favoritesOnly: _favoritesOnly,
                    );
                    final filtered = index.search(filter, favorites);
                    if (filtered.isEmpty) {
                      return const SliverToBoxAdapter(
                        child: Center(
                          child: Text('No se encontraron recetas.'),
                        ),
                      );
                    }
                    return SliverPadding(
                      padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
                      sliver: SliverList.builder(
                        itemCount: filtered.length + 1,
                        itemBuilder: (context, index) {
                          if (index == 0) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 14),
                              child: Semantics(
                                liveRegion: true,
                                child: Text(
                                  filtered.length == 1
                                      ? '1 receta encontrada'
                                      : '${filtered.length} recetas encontradas',
                                ),
                              ),
                            );
                          }
                          final recipe = filtered[index - 1];
                          return RecipePhotoCard(
                            key: ValueKey(recipe.id),
                            recipe: recipe,
                            trailingAction: FavoriteButton(recipeId: recipe.id),
                            detail:
                                '${recipe.kcalForPortion(1).toStringAsFixed(2)} kcal · ${recipe.minutes} min${recipe.vegan
                                    ? ' · Vegana'
                                    : recipe.vegetarian
                                    ? ' · Vegetariana'
                                    : ''}',
                            onTap: () => context.push('/recetas/${recipe.id}'),
                          );
                        },
                      ),
                    );
                  },
                ),
          ],
        ),
      ),
    ),
  );
}

final recipeDetailProvider = FutureProvider.autoDispose.family<Recipe, String>((
  ref,
  id,
) async {
  ref.watch(identidadSesionProvider);
  final result = await ref.watch(nutritionRepositoryProvider).recipe(id);
  if (result.falloOnull != null) throw result.falloOnull!;
  return result.valorOnull!;
});

class RecipeDetailScreen extends ConsumerWidget {
  const RecipeDetailScreen({super.key, required this.recipeId});
  final String recipeId;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Preparación')),
    body: ref
        .watch(recipeDetailProvider(recipeId))
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) =>
              const Center(child: Text('La receta no está disponible.')),
          data: (recipe) => MobilePage(
            children: [
              Row(
                children: [
                  Expanded(child: RecipeTitle(name: recipe.name)),
                  FavoriteButton(recipeId: recipe.id),
                ],
              ),
              Text('Dificultad: ${recipe.difficulty}'),
              if (recipe.recommendedGoals.isNotEmpty)
                Text(
                  'Metas: ${recipe.recommendedGoals.map((g) => NutritionCalculator.goals[g] ?? g).join(', ')}',
                ),
              Text(
                'Proteína ${recipe.protein.round()} g · Carbohidratos ${recipe.carbs.round()} g · Grasas ${recipe.fat.round()} g',
              ),
              if (recipe.tags.isNotEmpty)
                Wrap(
                  spacing: 8,
                  children: [
                    for (final tag in recipe.tags)
                      Chip(label: Text(tag.replaceAll('_', ' '))),
                  ],
                ),
              Text(
                '${recipe.kcalForPortion(1).toStringAsFixed(2)} kcal por porción base · ${recipe.minutes} min',
              ),
              const SizedBox(height: 20),
              ExpansionTile(
                title: const Text('Personalizar porción'),
                leading: const Icon(Icons.add_circle_outline),
                children: [
                  MealExtrasEditor(
                    key: ValueKey(
                      '${ref.watch(identidadSesionProvider).value}:${recipe.id}',
                    ),
                    meal: PlannedMeal(
                      id: recipe.id,
                      type: recipe.mealTypes.firstOrNull ?? 'almuerzo',
                      recipe: recipe,
                      multiplier: 1,
                    ),
                  ),
                ],
              ),
              RecipePreparation(recipe: recipe),
            ],
          ),
        ),
  );
}
